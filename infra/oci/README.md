# OCI Always Free Infrastructure (Terranix → OpenTofu)

Declared in [default.nix](./default.nix) using **Terranix** (reusing `ssh.identities.master` from `flake.nix`) and built via `nix build .#oci-config`.

Includes:
- `module.community_publisher` (`github.com/Malix-Labs/NixOS_Oracle-Cloud-Image//modules/community-publisher`)
- Hard quota guardrails (`oci_limits_quota.always_free`): home region capped to Always Free; all non-home subscribed regions derived from `data.oci_identity_region_subscriptions` and locked to `0`
- Networking: `vcn-main` (`10.0.0.0/16`), `subnet-public` (`10.0.1.0/24`), IGW, bootstrap SSH/ICMP security list
- Compute (latest NixOS custom images via `data.oci_core_images`): `nixos-arm-1` (2 OCPU, 12 GB, 100 GB) + `nixos-micro-1` & `nixos-micro-2` (50 GB each)

## Usage

```bash
cd infra/oci
nix build ../..#oci-config -o config.tf.json

# Decrypt the age-encrypted OCI signing key into a temporary FD/file for tofu
umask 077
key="$(mktemp)"
trap 'rm -f "$key"' EXIT
nix shell nixpkgs#age -c age -d -i ~/.ssh/master -o "$key" oci_api_key.pem.age

export TF_VAR_private_key_path="$key"
nix shell nixpkgs#opentofu -c tofu init
nix shell nixpkgs#opentofu -c tofu plan
```

## Importing Existing Resources

```bash
nix shell nixpkgs#opentofu -c tofu import \
  module.community_publisher.oci_identity_policy.marketplace_community_images \
  ocid1.policy.oc1..aaaaaaaaevdvibcxueeuculdrtriwnbsvrigrabe56pbjv746nzk2ptsh46a

nix shell nixpkgs#opentofu -c tofu import \
  'module.community_publisher.oci_objectstorage_bucket.staging[0]' \
  n/axpe8g3g739u/b/nixos-oci-staging
```
