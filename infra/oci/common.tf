locals {
  tenancy_ocid  = "ocid1.tenancy.oc1..aaaaaaaa3uswvegnl74v3goblax3hbchkjmq7sksjcokmjf5vpjqk44r7muq"
  user_ocid     = "ocid1.user.oc1..aaaaaaaadrlpokdkosrt242cppe6uaa7nqcgqmt43bkymsigqotulczznica"
  fingerprint   = "b1:b1:de:06:59:86:aa:e1:23:63:7a:ac:66:9f:68:3a"
  region        = "eu-paris-1"
  r2_account_id = "54409387230bba894e3a1a072f174780"
  r2_bucket     = "malix-tfstate"
  r2_endpoint   = "https://${local.r2_account_id}.r2.cloudflarestorage.com"
}

terraform {
  required_version = ">= 1.10.0"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 10.0"
    }
  }

  encryption {
    key_provider "pbkdf2" "main" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "main" {
      keys = key_provider.pbkdf2.main
    }

    state {
      method   = method.aes_gcm.main
      enforced = true
    }

    plan {
      method   = method.aes_gcm.main
      enforced = true
    }

    remote_state_data_sources {
      default {
        method = method.aes_gcm.main
      }
    }
  }
}

variable "private_key" {
  type        = string
  sensitive   = true
  description = "OCI API signing private key PEM (injected in-memory via TF_VAR_private_key; never written to disk)."
}

variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "OpenTofu state/plan encryption passphrase (injected in-memory via TF_VAR_state_passphrase)."
}

provider "oci" {
  tenancy_ocid = local.tenancy_ocid
  user_ocid    = local.user_ocid
  fingerprint  = local.fingerprint
  region       = local.region
  private_key  = var.private_key
}
