{ config, nixos-oracle-cloud-image, ... }:
let
  tenancyOcid = config.provider.oci.tenancy_ocid;
  region = config.provider.oci.region;
in
{
  imports = [ ../common.nix ];

  terraform.backend.s3.key = "oci/foundation/terraform.tfstate";

  data = {
    oci_identity_availability_domains.this.compartment_id = tenancyOcid;
    oci_identity_region_subscriptions.this.tenancy_id = tenancyOcid;
  };

  locals = {
    ad_name = "\${data.oci_identity_availability_domains.this.availability_domains[0].name}";
    non_home_regions = "\${[for r in data.oci_identity_region_subscriptions.this.region_subscriptions : r.region_name if !r.is_home_region]}";
  };

  # Reusable Marketplace Community Applications IAM policy + temporary staging bucket
  module.community_publisher = {
    source = "${nixos-oracle-cloud-image}/modules/community-publisher";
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

    # Monthly EUR 1.00 budget (minimum allowed by OCI) with alerts at €0.01 actual and €1.00 forecasted
    oci_budget_budget.always_free = {
      compartment_id = tenancyOcid;
      display_name = "Always_Free";
      amount = 1;
      reset_period = "MONTHLY";
      target_type = "COMPARTMENT";
      targets = [ tenancyOcid ];
    };

    oci_budget_alert_rule = {
      actual_1pct = {
        budget_id = "\${oci_budget_budget.always_free.id}";
        display_name = "actual-1pct";
        type = "ACTUAL";
        threshold = 1;
        threshold_type = "PERCENTAGE";
        recipients = "alixbrunetcontact@gmail.com";
        message = "OCI Always Free tenancy accrued non-zero actual spend (>= 1% of EUR 1.00 budget).";
      };

      forecast_100pct = {
        budget_id = "\${oci_budget_budget.always_free.id}";
        display_name = "forecast-100pct";
        type = "FORECAST";
        threshold = 100;
        threshold_type = "PERCENTAGE";
        recipients = "alixbrunetcontact@gmail.com";
        message = "OCI Always Free tenancy forecasted spend reached EUR 1.00 budget.";
      };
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
          protocol = "6"; # TCP (bootstrap SSH; remove once Tailscale is configured)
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
  };

  output = {
    subnet_id.value = "\${oci_core_subnet.public.id}";
    availability_domain.value = "\${local.ad_name}";
    community_publisher_policy_id.value = "\${module.community_publisher.policy_id}";
    community_publisher_bucket_name.value = "\${module.community_publisher.bucket_name}";
  };
}
