{ ssh, ... }:
let
  tenancyOcid = "ocid1.tenancy.oc1..aaaaaaaa3uswvegnl74v3goblax3hbchkjmq7sksjcokmjf5vpjqk44r7muq";
  userOcid = "ocid1.user.oc1..aaaaaaaadrlpokdkosrt242cppe6uaa7nqcgqmt43bkymsigqotulczznica";
  fingerprint = "b1:b1:de:06:59:86:aa:e1:23:63:7a:ac:66:9f:68:3a";
  region = "eu-paris-1";

  sshPublicKey = ssh.identities.master;

  mkNixosImage = arch: {
    compartment_id = tenancyOcid;
    operating_system = "NixOS";
    sort_by = "TIMECREATED";
    sort_order = "DESC";
    filter = {
      name = "display_name";
      values = [ "^NixOS Oracle Cloud \\(${arch}\\) v" ];
      regex = true;
    };
  };

  mkInstance =
    {
      name,
      shape,
      imageRef,
      bootVolumeGb,
      shapeConfig ? null,
    }:
    {
      availability_domain = "\${local.ad_name}";
      compartment_id = tenancyOcid;
      display_name = name;
      inherit shape;
      create_vnic_details = {
        subnet_id = "\${oci_core_subnet.public.id}";
        assign_public_ip = true;
        hostname_label = name;
      };
      source_details = {
        source_type = "image";
        source_id = "\${${imageRef}}";
        boot_volume_size_in_gbs = bootVolumeGb;
      };
      metadata.ssh_authorized_keys = sshPublicKey;
      preserve_boot_volume = false;
      # Never destroy/recreate running VMs just because a newer base image was released (deploy-rs updates the OS).
      lifecycle.ignore_changes = [ "source_details" ];
    }
    // (if shapeConfig != null then { shape_config = shapeConfig; } else { });
in
{
  terraform = {
    required_version = ">= 1.6.0";
    required_providers.oci = {
      source = "oracle/oci";
      version = ">= 6.0.0";
    };
  };

  variable.private_key = {
    type = "string";
    sensitive = true;
    description = "OCI API signing private key PEM (injected in-memory via TF_VAR_private_key; never written to disk).";
  };

  provider.oci = {
    tenancy_ocid = tenancyOcid;
    user_ocid = userOcid;
    inherit fingerprint region;
    private_key = "\${var.private_key}";
  };

  data = {
    oci_identity_availability_domains.this.compartment_id = tenancyOcid;
    oci_identity_region_subscriptions.this.tenancy_id = tenancyOcid;

    # Resolve latest NixOS custom images owned directly by this tenancy
    oci_core_images.nixos_x86_64 = mkNixosImage "x86_64-linux";
    oci_core_images.nixos_aarch64 = mkNixosImage "aarch64-linux";
  };

  locals = {
    ad_name = "\${data.oci_identity_availability_domains.this.availability_domains[0].name}";
    non_home_regions = "\${[for r in data.oci_identity_region_subscriptions.this.region_subscriptions : r.region_name if !r.is_home_region]}";
  };

  # Reusable Marketplace Community Applications IAM policy + temporary staging bucket
  module.community_publisher = {
    source = "github.com/Malix-Labs/NixOS_Oracle-Cloud-Image//modules/community-publisher";
    tenancy_id = tenancyOcid;
    compartment_id = tenancyOcid;
  };

  resource = {
    # Hard Always Free guardrails so accidental paid provisioning fails immediately
    oci_limits_quota.always_free = {
      compartment_id = tenancyOcid;
      name = "always-free-guardrails";
      description = "Hard-cap tenancy to Always Free compute and block storage in home region; zero non-home regions.";
      statements = "\${concat([\"set compute-core quota standard-a1-core-count to 2 in tenancy where request.region = ${region}\", \"set compute-memory quota standard-a1-memory-count to 12 in tenancy where request.region = ${region}\", \"set compute-core quota standard-e2-micro-core-count to 2 in tenancy where request.region = ${region}\", \"set block-storage quota total-storage-gb to 200 in tenancy where request.region = ${region}\"], [for r in local.non_home_regions : \"zero compute-core quotas in tenancy where request.region = \${r}\"], [for r in local.non_home_regions : \"zero block-storage quotas in tenancy where request.region = \${r}\"])}";
    };

    oci_core_vcn.main = {
      compartment_id = tenancyOcid;
      cidr_blocks = [ "10.0.0.0/16" ];
      display_name = "vcn-main";
      dns_label = "main";
    };

    oci_core_internet_gateway.main = {
      compartment_id = tenancyOcid;
      vcn_id = "\${oci_core_vcn.main.id}";
      display_name = "igw-main";
      enabled = true;
    };

    oci_core_route_table.public = {
      compartment_id = tenancyOcid;
      vcn_id = "\${oci_core_vcn.main.id}";
      display_name = "rt-public";
      route_rules = {
        destination = "0.0.0.0/0";
        destination_type = "CIDR_BLOCK";
        network_entity_id = "\${oci_core_internet_gateway.main.id}";
      };
    };

    oci_core_security_list.public = {
      compartment_id = tenancyOcid;
      vcn_id = "\${oci_core_vcn.main.id}";
      display_name = "sl-public";
      egress_security_rules = {
        destination = "0.0.0.0/0";
        protocol = "all";
      };
      ingress_security_rules = [
        {
          protocol = "6"; # TCP
          source = "0.0.0.0/0";
          tcp_options = {
            min = 22;
            max = 22;
          };
        }
        {
          protocol = "1"; # ICMP path MTU discovery
          source = "0.0.0.0/0";
          icmp_options = {
            type = 3;
            code = 4;
          };
        }
      ];
    };

    oci_core_subnet.public = {
      compartment_id = tenancyOcid;
      vcn_id = "\${oci_core_vcn.main.id}";
      cidr_block = "10.0.1.0/24";
      display_name = "subnet-public";
      dns_label = "public";
      route_table_id = "\${oci_core_route_table.public.id}";
      security_list_ids = [ "\${oci_core_security_list.public.id}" ];
    };

    oci_core_instance = {
      # 1x Ampere A1 (2 OCPUs, 12 GB RAM, 100 GB boot volume)
      arm_1 = mkInstance {
        name = "nixos-arm-1";
        shape = "VM.Standard.A1.Flex";
        imageRef = "data.oci_core_images.nixos_aarch64.images[0].id";
        bootVolumeGb = 100;
        shapeConfig = {
          ocpus = 2;
          memory_in_gbs = 12;
        };
      };

      # 2x AMD E2.1.Micro (1/8 OCPU, 1 GB RAM, 50 GB boot volume each -> 200 GB total)
      micro_1 = mkInstance {
        name = "nixos-micro-1";
        shape = "VM.Standard.E2.1.Micro";
        imageRef = "data.oci_core_images.nixos_x86_64.images[0].id";
        bootVolumeGb = 50;
      };

      micro_2 = mkInstance {
        name = "nixos-micro-2";
        shape = "VM.Standard.E2.1.Micro";
        imageRef = "data.oci_core_images.nixos_x86_64.images[0].id";
        bootVolumeGb = 50;
      };
    };
  };

  output = {
    arm_1_public_ip.value = "\${oci_core_instance.arm_1.public_ip}";
    micro_1_public_ip.value = "\${oci_core_instance.micro_1.public_ip}";
    micro_2_public_ip.value = "\${oci_core_instance.micro_2.public_ip}";
    availability_domain.value = "\${local.ad_name}";
    community_publisher_policy_id.value = "\${module.community_publisher.policy_id}";
    community_publisher_bucket_name.value = "\${module.community_publisher.bucket_name}";
  };
}
