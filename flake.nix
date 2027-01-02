rec # to pass `nixConfig` as an argument
{
  inputs = {

    nixpkgs-stable.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs-unstable.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

    determinate = {
      url = "github:DeterminateSystems/determinate";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Temporary until https://github.com/nix-community/home-manager/pull/10134 merges
    home-manager-pr-10134 = {
      url = "github:nix-community/home-manager/pull/10134/head";
      flake = false;
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    cachyos-kernel = {
      url = "github:xddxdd/nix-cachyos-kernel/release";
      # inputs.nixpkgs.follows # shoudln't be set, see https://github.com/xddxdd/nix-cachyos-kernel#how-to-use-kernels
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    l5p-keyboard-rgb = {
      url = "github:4JX/L5P-Keyboard-RGB";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixos-winpe = {
      url = "github:Malix-Labs/NixOS_WinPE";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    declarative-flatpak.url = "github:in-a-dil-emma/declarative-flatpak/v4.1.9";
    # nix-flatpak.url = "github:gmodena/nix-flatpak";

    nix-gaming-edge = {
      url = "github:powerofthe69/nix-gaming-edge";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    agent-quota-timer-utils = {
      url = "https://gist.github.com/Malix-Labs/663d4910dfb3eb71018b1f1c2d9bcd64";
      type = "git";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    schemas-evaluator = {
      url = "github:Malix-Labs/Nix_Schemas-Evaluator";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs-unstable";
    };

    template-nix = {
      url = "github:Malix-Labs/Template-Nix";
      inputs = {
        nixpkgs.follows = "nixpkgs-unstable";
        flake-parts.follows = "flake-parts";
      };
    };

    vaultix = {
      url = "github:milieuim/vaultix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    terranix = {
      url = "github:terranix/terranix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixos-oracle-cloud-image = {
      url = "github:Malix-Labs/NixOS_Oracle-Cloud-Image";
      inputs = {
        nixpkgs.follows = "nixpkgs-unstable";
        flake-parts.follows = "flake-parts";
        template-nix.follows = "template-nix";
      };
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nix-remote = {
      url = "github:Malix-Labs/Nix_Remote-Builders-Distributed";
      inputs = {
        nixpkgs.follows = "nixpkgs-unstable";
        flake-parts.follows = "flake-parts";
        template-nix.follows = "template-nix";
      };
    };

    gemini-web-sync = {
      url = "github:Malix-Labs/Gemini-Web_Sync";
      inputs = {
        nixpkgs.follows = "nixpkgs-unstable";
        flake-parts.follows = "flake-parts";
        template-nix.follows = "template-nix";
      };
    };
  };

  nixConfig = {
    extra-experimental-features = [
      "nix-command"
      "flakes"
      "pipe-operators"
    ];
    lint-url-literals = "warn";
    log-lines = 50;

    extra-substituters = [
      "https://nix-community.cachix.org/"

      "https://install.determinate.systems"

      "https://cache.lantian.pub/lantian"
      "https://nix-cache.tokidoki.dev/tokidoki"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="

      "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
      "cache.flakehub.com-4:Asi8qIv291s0aYLyH6IOnr5Kf6+OF14WVjkE6t3xMio="

      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "tokidoki:MD4VWt3kK8Fmz3jkiGoNRJIW31/QAm7l1Dcgz2Xa4hk="
    ];
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      nixpkgs-chosen = inputs.nixpkgs-unstable;

      username = "malix";
      hostName = "${username}-legion-nixos";
      usbHostName = "usb-remote";
      dotfilesDirectory = "Repositories/Malix-Labs/dotfiles";
      privateDotfilesDirectory = "Repositories/Malix-Labs/dotfiles-private";
      secretsDir = "./nix/users/${username}/secrets";

      ssh = {
        dir = ".ssh";
        identities = {
          master = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFEbJzrHvhXgm5jvL4clxiKcGSWt076D+kPZt+a+ZcRQ Malix - Alix Brunet";
        };
        hosts = {
          ${hostName} =
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOm09W/QGDr5r1H/PymZ9GkO4R44eKxjRXy7HKLBc4AM root@malix-legion-nixos";
          ${usbHostName} =
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFt75zBTjGYGtQVq+1FPVgQTzLUphihmah18Lm5iIFwX root@usb-remote";
        };
      };

      specialArgs = inputs // {
        inherit
          nixConfig
          nixpkgs-chosen
          username
          hostName
          usbHostName
          dotfilesDirectory
          privateDotfilesDirectory
          ssh
          ;
      };
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.template-nix.flakeModules.default
        inputs.vaultix.flakeModules.default
      ];

      perSystem =
        {
          config,
          inputs',
          pkgs,
          ...
        }:
        {
          _module.args.pkgs = inputs'.nixpkgs-unstable.legacyPackages;

          templateNix.flakeChecker.nixpkgsKeys = [
            "nixpkgs-unstable"
            "nixpkgs-stable"
          ];

          pre-commit.settings.hooks.editorconfig-checker.excludes = [
            "^nix/users/[^/]+/secrets/cache/"
            "^symlinks/"
          ];

          packages =
            pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
              flash-usb-remote = pkgs.writeShellApplication {
                name = "flash-usb-remote";
                runtimeInputs = with pkgs; [
                  rage
                  coreutils
                  util-linux
                  inputs'.disko.packages.disko-install
                ];
                text = ''
                  USB_HOSTNAME="''${USB_HOSTNAME:-${usbHostName}}" \
                  MASTER_KEY_PUB="''${MASTER_KEY_PUB:-${ssh.identities.master}}" \
                  exec ${./scripts/flash-usb-remote.bash} "$@"
                '';
              };
            }
            // {
              inherit (inputs'.gemini-web-sync.packages) notify-gemini-skills;
            }
            // (
              let
                mkOciConfig =
                  stack:
                  inputs.terranix.lib.terranixConfiguration {
                    inherit (pkgs.stdenv.hostPlatform) system;
                    extraArgs = {
                      inherit ssh;
                      inherit (inputs) nixos-oracle-cloud-image;
                    };
                    modules = [ ./infra/oci/${stack} ];
                  };
                oci-foundation-config = mkOciConfig "foundation";
                oci-compute-config = mkOciConfig "compute";
                ociTofu = pkgs.opentofu.withPlugins (p: [ p.oracle_oci ]);
              in
              {
                inherit oci-foundation-config oci-compute-config;
                oci = pkgs.writeShellApplication {
                  name = "oci";
                  runtimeInputs = [
                    pkgs.rage
                    ociTofu
                  ];
                  text = ''
                    oci_root="''${OCI_DIR:-infra/oci}"
                    stack="''${1:-}"
                    case "$stack" in
                      foundation)
                        cfg="${oci-foundation-config}"
                        shift
                        ;;
                      compute)
                        cfg="${oci-compute-config}"
                        shift
                        ;;
                      *)
                        echo "Usage: oci <foundation|compute> <tofu-args...>" >&2
                        exit 1
                        ;;
                    esac
                    stack_dir="$oci_root/$stack"
                    mkdir -p "$stack_dir"
                    cp -f "$cfg" "$stack_dir/config.tf.json"
                    chmod 644 "$stack_dir/config.tf.json"
                    unset TF_CLI_CONFIG_FILE TOFU_CLI_CONFIG_FILE
                    if [ "''${1:-}" = "init" ]; then
                      rm -f "$stack_dir/.terraform.lock.hcl"
                    fi
                    if [ "''${1:-}" = "validate" ] || [ "''${1:-}" = "fmt" ] || [ "''${1:-} ''${2:-}" = "init -backend=false" ]; then
                      TF_VAR_state_passphrase="''${TF_VAR_state_passphrase:-validation-only-dummy-passphrase-not-secret}"
                      export TF_VAR_state_passphrase
                      exec tofu -chdir="$stack_dir" "$@"
                    fi
                    identity="''${AGE_IDENTITY:-$HOME/${ssh.dir}/master}"
                    TF_VAR_private_key="$(rage -d -i "$identity" "$oci_root/oci_api_key.pem.age")"
                    TF_VAR_state_passphrase="$(rage -d -i "$identity" "$oci_root/state_passphrase.age")"
                    r2_env="$(rage -d -i "$identity" "$oci_root/r2_credentials.age")"
                    while IFS='=' read -r k v; do
                      [ -n "$k" ] && export "$k=$v"
                    done <<< "$r2_env"
                    unset r2_env
                    export TF_VAR_private_key TF_VAR_state_passphrase
                    exec tofu -chdir="$stack_dir" "$@"
                  '';
                };
              }
            );

          devShells.default = pkgs.mkShell {
            inputsFrom = [ config.devShells.template ];
            shellHook = ''
              # Workaround for google-antigravity/antigravity-cli#2248
              git update-index --skip-worktree symlinks/.gemini/config/config.json 2>/dev/null || true
            '';
          };
        };

      flake = {
        vaultix = {
          identity = "$HOME/${ssh.dir}/master";
          defaultSecretDirectory = secretsDir;
          cache = "${secretsDir}/cache"; # see https://github.com/milieuim/vaultix/issues/64
          extraPackages = [ nixpkgs-chosen.legacyPackages.x86_64-linux.age-plugin-tpm ];
        };

        nixosConfigurations.${hostName} = nixpkgs-chosen.lib.nixosSystem {
          inherit specialArgs;
          modules = [
            inputs.determinate.nixosModules.default

            inputs.lanzaboote.nixosModules.lanzaboote

            ./nix/base.nix
            ./nix/configuration.nix

            ./nix/hardware-configuration.nix
            inputs.nixos-hardware.nixosModules.lenovo-legion-15ach6h-hybrid # https://github.com/NixOS/nixos-hardware/tree/master/lenovo/legion/15ach6h
            inputs.nixos-winpe.nixosModules.lenovo-legion-15ach6h
            ./nix/nixos-hardware-override.nix
            ./nix/disko.nix

            inputs.home-manager.nixosModules.default
            ./nix/base-hm.nix
          ];
        };

        nixosConfigurations.${usbHostName} = nixpkgs-chosen.lib.nixosSystem {
          inherit specialArgs;
          modules = [
            ./nix/base.nix
            inputs.impermanence.nixosModules.default
            ./nix/hosts/${usbHostName}/disko.nix
            ./nix/hosts/${usbHostName}/configuration.nix
          ];
        };

        deploy.nodes.${usbHostName} =
          let
            targetConfig = inputs.self.nixosConfigurations.${usbHostName};
          in
          {
            hostname = usbHostName;
            profiles.system = {
              user = "root";
              sshUser = "root";
              path =
                inputs.deploy-rs.lib.${targetConfig.pkgs.stdenv.hostPlatform.system}.activate.nixos
                  targetConfig;
            };
          };
      };
    };
}
