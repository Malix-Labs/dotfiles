{
  config,
  pkgs,
  lib,
  username,
  hostName,
  usbHostName,
  self,
  ...
}:
{
  networking = {
    hostName = usbHostName;
    # Lightweight Wi-Fi daemon with built-in DHCP (+2.5MB), managed interactively via iwctl
    wireless.iwd = {
      enable = true;
      settings.Settings.EnableNetworkConfiguration = true;
    };
  };
  nixpkgs.hostPlatform = "x86_64-linux";
  users = {
    mutableUsers = false;
    users.${username}.hashedPasswordFile = config.vaultix.secrets.malix_password.path;
  };

  boot = {
    # Bootloader configured for portable USB (do not alter host motherboard NVRAM)
    loader.systemd-boot = {
      enable = true;
      configurationLimit = 2;
    };

    # Automatic reboot after 10s on kernel panic (avoids indefinite freeze on headless machines)
    kernelParams = [ "panic=10" ];

    # Generic x86_64 storage and USB hardware support in initrd
    initrd.availableKernelModules = [
      "xhci_pci"
      "ehci_pci"
      "ahci"
      "usb_storage"
      "sd_mod"
      "nvme"
      "uas"
      "rtsx_pci_sdmmc"
    ];
  };

  system = {
    # Ensure user/group resolution works if directories need to be created during initial install
    activationScripts.createPersistentStorageDirs.deps = [
      "etc"
      "users"
      "groups"
    ];
    stateVersion = "26.05";
  };

  environment = {
    # Impermanence: state persisted explicitly on /persist (/nix/persist)
    persistence."/persist" = {
      hideMounts = true;
      enableWarnings = false;
      directories = [
        "/var/log/journal"
        "/var/lib/tailscale"
        "/var/lib/iwd"
        "/etc/ssh"
      ];
    };

    # Universal cross-shell SSH logging to systemd journal (interactive and remote command tasks)
    shellInit = ''
      if [ -n "$SSH_CONNECTION" ] && [ -z "$ALREADY_LOGGED" ]; then
        case "$BASH_EXECUTION_STRING" in
          *nix-daemon*|*nix-store*|*sftp-server*|*scp*) ;;
          *)
            export ALREADY_LOGGED=1
            exec > >(tee >(systemd-cat -t "$USER")) 2>&1
            ;;
        esac
      fi
    '';

    systemPackages = with pkgs; [
      btop
      tmux
    ];
  };

  systemd = {
    # Compatibility symlink for any legacy references to /nix/persist
    tmpfiles.rules = [
      "L+ /nix/persist - - - - /persist"
    ];

    # TTY1 Display Kiosk: btop + live journalctl stream in dynamically tiled tmux
    services = {
      "autovt@tty1".enable = false;
      "getty@tty1".enable = false;
      display-kiosk = {
        description = "TTY1 btop and journal monitor kiosk";
        wantedBy = [ "multi-user.target" ];
        after = [ "multi-user.target" ];
        conflicts = [
          "getty@tty1.service"
          "autovt@tty1.service"
        ];
        serviceConfig = {
          StandardInput = "tty";
          StandardOutput = "tty";
          TTYPath = "/dev/tty1";
          TTYReset = true;
          TTYVHangup = true;
          TTYVTDisallocate = true;
          Restart = "always";
          RestartSec = "2s";
          ExecStart = pkgs.writeShellScript "display-kiosk" ''
            ${lib.getExe pkgs.tmux} kill-session -t kiosk 2>/dev/null || true
            exec ${lib.getExe pkgs.tmux} new-session -s kiosk -d "${lib.getExe pkgs.btop}" \; \
              set-option -g status off \; \
              set-option -g pane-border-status off \; \
              split-window -t kiosk "${lib.getExe' pkgs.systemd "journalctl"} -f -o short-iso -n 50" \; \
              set-hook -g window-resized 'if-shell -F "#{e|>=:#{window_width},#{e|*:#{window_height},2}}" "select-layout even-horizontal" "select-layout even-vertical"' \; \
              if-shell -F "#{e|>=:#{window_width},#{e|*:#{window_height},2}}" "select-layout -t kiosk even-horizontal" "select-layout -t kiosk even-vertical" \; \
              attach-session -t kiosk
          '';
          ExecStop = "${lib.getExe pkgs.tmux} kill-session -t kiosk";
        };
      };
    };
  };

  services = {
    # Journald persistent logging with structured RFC 42 settings
    journald.settings.Journal = {
      Storage = "persistent";
      MaxRetentionSec = "30day";
      SystemMaxUse = "200M";
      SystemMaxFileSize = "50M";
    };

    # OpenSSH server with host key configured on /persist
    openssh.hostKeys = [
      {
        type = "ed25519";
        path = "/etc/ssh/ssh_host_ed25519_key";
      }
    ];

    # Headless power policy: prevent laptop suspend on lid close
    logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandleLidSwitchExternalPower = "ignore";
    };

    # Tailscale unattended remote access
    tailscale = {
      enable = true;
      extraUpFlags = [
        "--hostname=${config.networking.hostName}"
        "--ssh"
      ];
      authKeyFile = lib.mkIf (
        config.vaultix.secrets ? tailscale_authkey
      ) config.vaultix.secrets.tailscale_authkey.path;
    };
  };

  vaultix = {
    secrets = {
      malix_password.file = ./password.age;
      tailscale_authkey.file = ./tailscale_authkey.age;
    };
    beforeUserborn = [ "malix_password" ];
  };

  security.sudo.wheelNeedsPassword = false;

  nix = {
    distributedBuilds = true;
    buildMachines = [
      {
        inherit hostName; # "malix-legion-nixos" via specialArgs & Tailscale MagicDNS
        sshUser = "nix-builder";
        sshKey = "/persist/etc/ssh/ssh_host_ed25519_key";
        protocol = "ssh-ng";
        systems = [ self.nixosConfigurations.${hostName}.config.nixpkgs.hostPlatform.system ];
        maxJobs = 4;
        speedFactor = 4;
        supportedFeatures = [
          "big-parallel"
          "kvm"
        ];
      }
    ];
  };

  programs.nh.clean = {
    extraArgs = "--keep 3";
    dates = "weekly";
  };
}
