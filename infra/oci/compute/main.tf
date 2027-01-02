terraform {
  backend "s3" {
    key = "oci/compute/terraform.tfstate"
  }
}

variable "ssh_public_key" {
  type        = string
  description = "SSH public key injected from flake.nix via nix.auto.tfvars.json."
}

data "terraform_remote_state" "foundation" {
  backend = "s3"
  config = {
    bucket                      = local.r2_bucket
    key                         = "oci/foundation/terraform.tfstate"
    region                      = "auto"
    endpoints                   = { s3 = local.r2_endpoint }
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

# Resolve latest NixOS custom images owned directly by this tenancy
data "oci_core_images" "nixos_x86_64" {
  compartment_id   = local.tenancy_ocid
  operating_system = "NixOS"
  sort_by          = "TIMECREATED"
  sort_order       = "DESC"

  filter {
    name   = "display_name"
    values = ["^NixOS Oracle Cloud \\(x86_64-linux\\) v"]
    regex  = true
  }
}

data "oci_core_images" "nixos_aarch64" {
  compartment_id   = local.tenancy_ocid
  operating_system = "NixOS"
  sort_by          = "TIMECREATED"
  sort_order       = "DESC"

  filter {
    name   = "display_name"
    values = ["^NixOS Oracle Cloud \\(aarch64-linux\\) v"]
    regex  = true
  }
}

# 1x Ampere A1 (2 OCPUs, 12 GB RAM, 100 GB boot volume)
resource "oci_core_instance" "arm_1" {
  availability_domain = data.terraform_remote_state.foundation.outputs.availability_domain
  compartment_id      = local.tenancy_ocid
  display_name        = "nixos-arm-1"
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    ocpus         = 2
    memory_in_gbs = 12
  }

  create_vnic_details {
    subnet_id        = data.terraform_remote_state.foundation.outputs.subnet_id
    assign_public_ip = true
    hostname_label   = "nixos-arm-1"
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.nixos_aarch64.images[0].id
    boot_volume_size_in_gbs = 100
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
  }

  preserve_boot_volume = false

  # Never destroy/recreate running VMs just because a newer base image was released.
  lifecycle {
    ignore_changes = [source_details]
  }
}

# 2x AMD E2.1.Micro (1/8 OCPU, 1 GB RAM, 50 GB boot volume each -> 200 GB total)
resource "oci_core_instance" "micro_1" {
  availability_domain = data.terraform_remote_state.foundation.outputs.availability_domain
  compartment_id      = local.tenancy_ocid
  display_name        = "nixos-micro-1"
  shape               = "VM.Standard.E2.1.Micro"

  create_vnic_details {
    subnet_id        = data.terraform_remote_state.foundation.outputs.subnet_id
    assign_public_ip = true
    hostname_label   = "nixos-micro-1"
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.nixos_x86_64.images[0].id
    boot_volume_size_in_gbs = 50
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
  }

  preserve_boot_volume = false

  lifecycle {
    ignore_changes = [source_details]
  }
}

resource "oci_core_instance" "micro_2" {
  availability_domain = data.terraform_remote_state.foundation.outputs.availability_domain
  compartment_id      = local.tenancy_ocid
  display_name        = "nixos-micro-2"
  shape               = "VM.Standard.E2.1.Micro"

  create_vnic_details {
    subnet_id        = data.terraform_remote_state.foundation.outputs.subnet_id
    assign_public_ip = true
    hostname_label   = "nixos-micro-2"
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.nixos_x86_64.images[0].id
    boot_volume_size_in_gbs = 50
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
  }

  preserve_boot_volume = false

  lifecycle {
    ignore_changes = [source_details]
  }
}

output "arm_1_public_ip" {
  value = oci_core_instance.arm_1.public_ip
}

output "micro_1_public_ip" {
  value = oci_core_instance.micro_1.public_ip
}

output "micro_2_public_ip" {
  value = oci_core_instance.micro_2.public_ip
}
