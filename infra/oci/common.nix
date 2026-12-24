let
  tenancyOcid = "ocid1.tenancy.oc1..aaaaaaaa3uswvegnl74v3goblax3hbchkjmq7sksjcokmjf5vpjqk44r7muq";
  userOcid = "ocid1.user.oc1..aaaaaaaadrlpokdkosrt242cppe6uaa7nqcgqmt43bkymsigqotulczznica";
  fingerprint = "b1:b1:de:06:59:86:aa:e1:23:63:7a:ac:66:9f:68:3a";
  region = "eu-paris-1";
in
{
  terraform = {
    required_version = ">= 1.7.0";
    required_providers.oci = {
      source = "oracle/oci";
      version = ">= 6.0.0";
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
