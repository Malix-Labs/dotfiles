{ config, ssh, ... }:
let
  tenancyOcid = config.provider.oci.tenancy_ocid;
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
      availability_domain = "\${data.terraform_remote_state.foundation.outputs.availability_domain}";
      compartment_id = tenancyOcid;
      display_name = name;
      inherit shape;
      create_vnic_details = {
        subnet_id = "\${data.terraform_remote_state.foundation.outputs.subnet_id}";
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
  imports = [ ../common.nix ];

  terraform = {
    backend.s3.key = "oci/compute/terraform.tfstate";
    encryption.remote_state_data_sources.default.method = "method.aes_gcm.main";
  };

  data = {
    terraform_remote_state.foundation = {
      backend = "s3";
      config = config.terraform.backend.s3 // {
        key = "oci/foundation/terraform.tfstate";
      };
    };

    # Resolve latest NixOS custom images owned directly by this tenancy
    oci_core_images = {
      nixos_x86_64 = mkNixosImage "x86_64-linux";
      nixos_aarch64 = mkNixosImage "aarch64-linux";
    };
  };

  resource.oci_core_instance = {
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

  output = {
    arm_1_public_ip.value = "\${oci_core_instance.arm_1.public_ip}";
    micro_1_public_ip.value = "\${oci_core_instance.micro_1.public_ip}";
    micro_2_public_ip.value = "\${oci_core_instance.micro_2.public_ip}";
  };
}
