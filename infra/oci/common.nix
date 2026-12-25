let
  tenancyOcid = "ocid1.tenancy.oc1..aaaaaaaa3uswvegnl74v3goblax3hbchkjmq7sksjcokmjf5vpjqk44r7muq";
  userOcid = "ocid1.user.oc1..aaaaaaaadrlpokdkosrt242cppe6uaa7nqcgqmt43bkymsigqotulczznica";
  fingerprint = "b1:b1:de:06:59:86:aa:e1:23:63:7a:ac:66:9f:68:3a";
  region = "eu-paris-1";
  r2AccountId = "54409387230bba894e3a1a072f174780";
in
{
  terraform = {
    required_version = ">= 1.10.0";
    required_providers.oci = {
      source = "oracle/oci";
      version = ">= 6.0.0";
    };

    backend.s3 = {
      bucket = "malix-tfstate";
      region = "auto";
      endpoints.s3 = "https://${r2AccountId}.r2.cloudflarestorage.com";
      use_lockfile = true;
      skip_credentials_validation = true;
      skip_metadata_api_check = true;
      skip_region_validation = true;
      skip_requesting_account_id = true;
      skip_s3_checksum = true;
      use_path_style = true;
    };

    encryption = {
      key_provider.pbkdf2.main = {
        passphrase = "\${var.state_passphrase}";
      };
      method.aes_gcm.main = {
        keys = "key_provider.pbkdf2.main";
      };
      state = {
        method = "method.aes_gcm.main";
        enforced = true;
      };
      plan = {
        method = "method.aes_gcm.main";
        enforced = true;
      };
    };
  };

  variable = {
    private_key = {
      type = "string";
      sensitive = true;
      description = "OCI API signing private key PEM (injected in-memory via TF_VAR_private_key; never written to disk).";
    };

    state_passphrase = {
      type = "string";
      sensitive = true;
      description = "OpenTofu state/plan encryption passphrase (injected in-memory via TF_VAR_state_passphrase).";
    };
  };

  provider.oci = {
    tenancy_ocid = tenancyOcid;
    user_ocid = userOcid;
    inherit fingerprint region;
    private_key = "\${var.private_key}";
  };
}
