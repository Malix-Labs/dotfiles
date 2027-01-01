{
  lib,
  config,
  osConfig,

  pkgs,
  pkgs-unstable,

  dotfilesDirectory,
  privateDotfilesDirectory,
  ssh,

  declarative-flatpak,

  agent-quota-timer-utils,

  nix-index-database,
  nix-remote,
  home-manager-pr-10134,

  ...
}:
let
  mapSymlinks =
    paths:
    lib.genAttrs paths (path: {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/${dotfilesDirectory}/symlinks/${path}";
    });

  agentsMd = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/${dotfilesDirectory}/agents/AGENTS.md";
  privateDotfilesPath = "${config.home.homeDirectory}/${privateDotfilesDirectory}";

  nu = lib.getExe pkgs.nushell;
  sshDir = "${config.home.homeDirectory}/${ssh.dir}";

  vcs.user = {
    name = "Malix - Alix Brunet";
    email = "alixbrunetcontact@gmail.com";
  };

  wrapWithSecretEnv =
    {
      pkg,
      name ? baseNameOf (lib.getExe pkg),
      secrets,
    }:
    let
      wrapArgs =
        secrets
        |> lib.attrsToList
        |> lib.concatMap (
          { name, value }: [
            "--run"
            ''if [ -f "${value}" ]; then export ${name}="$(< "${value}")"; fi''
          ]
        )
        |> lib.escapeShellArgs;
    in
    pkgs.symlinkJoin {
      name = "${name}-secret-wrapped";
      pname = pkg.pname or name;
      version = pkg.version or "";
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/${name}" ${wrapArgs}
      '';
      passthru = (pkg.passthru or { }) // {
        unwrapped = pkg;
        pname = pkg.pname or name;
      };
      meta = (pkg.meta or { }) // {
        mainProgram = name;
        outputsToInstall = [ "out" ];
      };
    };

  secretPath = name: osConfig.vaultix.secrets.${name}.path;
  withGithubToken =
    pkg:
    wrapWithSecretEnv {
      inherit pkg;
      secrets.GITHUB_TOKEN = secretPath "github_token";
    };
in
{
  imports = [
    declarative-flatpak.homeModules.default
    ./gaming-user.nix
    agent-quota-timer-utils.homeModules.default
    nix-index-database.homeModules.nix-index
    nix-remote.homeManagerModules.default
    "${home-manager-pr-10134}/modules/agents/skills.nix" # Temporary until https://github.com/nix-community/home-manager/pull/10134 merges
  ];

  home = {
    stateVersion = "25.11"; # NEVER MUTATE
    packages = with pkgs; [
      audacity
      gitkraken
      simplex-chat-desktop

      (withGithubToken devenv)
      (wrapWithSecretEnv {
        pkg = glab;
        secrets.GITLAB_TOKEN = secretPath "gitlab_token";
      })
      (withGithubToken osConfig.nix.package)

      # BLOCKED-BY: https://github.com/NixOS/nixpkgs/pull/609605
      # Upstream: https://codeberg.org/forgejo-contrib/forgejo-cli/pulls/826
      (forgejo-cli.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          (fetchurl {
            url = "https://codeberg.org/forgejo-contrib/forgejo-cli/commit/4886784a07f9e297f6834d2046a0f51149ffe356.patch";
            hash = "sha256-2j8GASGyAwTEDmFB7tikT5UBPUEEnrj4Bq03L8wZEfE=";
          })
        ];
      }))
      tea

      antigravity-hub
    ];
    activation.ensurePrivateDotfiles = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      privateDir=${lib.escapeShellArg privateDotfilesPath}
      if [ ! -d "$privateDir" ]; then
        run mkdir -p "$(dirname "$privateDir")"
        run env GIT_TERMINAL_PROMPT=0 ${lib.getExe config.programs.git.package} \
          -c credential.helper= \
          -c credential.helper=${lib.escapeShellArg "!${lib.getExe (withGithubToken config.programs.gh.package)} auth git-credential"} \
          clone https://github.com/Malix-Labs/dotfiles-private.git "$privateDir" \
          || echo "warning: could not clone Malix-Labs/dotfiles-private into $privateDir" >&2
      fi
    '';
  };

  agents.skills.bundles = [ ../agents/skills ];

  xdg.configFile = mapSymlinks [ "zed" ] // {
    "opencode/AGENTS.md".source = agentsMd;
    # BLOCKED-BY: https://github.com/carapace-sh/carapace-bridge/pull/364
    # carapace-bridge runs zsh with --no-rcs, skipping NixOS fpath setup in /etc/zshenv
    "carapace/bridge/zsh/.zshrc".text = ''
      for dir in ''${(s.:.)XDG_DATA_DIRS}; do
        [[ -d "$dir/zsh/site-functions" ]] && fpath+=("$dir/zsh/site-functions")
      done
    '';
  };
  home.file =
    mapSymlinks [
      ".gemini/config"
      ".gemini/antigravity-cli"
    ]
    // lib.genAttrs [
      ".gemini/AGENTS.md"
      ".codex/AGENTS.md"
      ".copilot/copilot-instructions.md"
      ".pi/agent/AGENTS.md"
      ".omp/agent/AGENTS.md"
    ] (lib.const { source = agentsMd; })
    // {
      ".agents/skills/personal".source =
        config.lib.file.mkOutOfStoreSymlink "${privateDotfilesPath}/skills/personal";
    };

  programs = {
    nix-remote = {
      enable = true;
      settings = {
        repo = "Malix-Labs/dotfiles";
      };
    };

    nix-index = {
      enable = true;
      package = nix-index-database.packages.${pkgs.stdenv.hostPlatform.system}.nix-index-with-small-db;
    };

    nix-index-database.comma.enable = true;

    flake-edit.enable = true;

    nushell = {
      enable = true;
      loadSessionVariables = true;
      settings = {
        show_banner = false;
      };
    };

    bash = {
      enable = true;
      initExtra = ''
        if [[ $- == *i* ]] && \
          [ -z "$BASH_EXECUTION_STRING" ] && \
          [ "$TERM" != "dumb" ] && \
          [[ ! "$(< /proc/$PPID/comm)" =~ ^nu(shell)?$ ]];
        then
          if shopt -q login_shell; then
            exec ${nu} --login
          else
            exec ${nu}
          fi
        fi
      '';
    };

    nix-your-shell.enable = true;

    btop.enable = true;

    direnv.enable = true;

    carapace = {
      enable = true;
      environment.CARAPACE_BRIDGES = "fish,bash,zsh";
      extraPackages = with pkgs; [
        fish
        bash
        zsh
      ];
    };

    starship.enable = true;

    git = {
      enable = true;
      package = pkgs.gitFull;
      lfs.enable = true;
      settings = {
        inherit (vcs) user;
        core.fsmonitor = true;
        feature.manyFiles = true;
        checkout = {
          workers = 0;
          thresholdForParallelism = 500;
        };
        pull.rebase = "merges";
        rebase = {
          rebaseMerges = true;
          autoSquash = true;
          autoStash = true;
          missingCommitsCheck = "error";
        };
        merge = {
          autoStash = true;
          conflictStyle = "zdiff3";
        };
        push = {
          autoSetupRemote = true;
          useForceIfIncludes = true;
        };
        diff = {
          algorithm = "histogram";
          colorMoved = "dimmed-zebra";
          colorMovedWS = "allow-indentation-change";
          renames = "copies";
        };
        commit.verbose = 2;
        fetch = {
          all = true;
          prune = true;
          pruneTags = true;
        };
        column.ui = "auto dense";
        alias = {
          "uncommit" = "reset --soft HEAD~1";
          "recommit" = "commit --reuse-message ORIG_HEAD";
          "pf" = "push --force-with-lease";
          "fixpush" = "!git commit --amend --no-edit && git push --force-with-lease";
          "remote-swap" =
            "!f() { git remote rename origin upstream && git remote add origin \"$1\" && git fetch origin; }; f";
          "remote-unfork" =
            "!git remote remove origin && git remote rename upstream origin && git fetch origin";
          "imerge" = ''
            !f() {
              [ $# -eq 1 ] || { echo "usage: git imerge <target>" >&2; return 2; }
              commits=$(git rev-list --reverse --topo-order HEAD.."$1") || return
              for commit in $commits; do
                git merge "$commit" || return
              done;
            }; f'';
          "cmerge" = ''
            !f() {
              [ $# -eq 1 ] || { echo "usage: git cmerge <target>" >&2; return 2; }

              if git merge-tree --write-tree HEAD "$1" >/dev/null; then
                exec git merge "$1" --no-edit
              fi

              last_clean=
              commits=$(git rev-list --reverse --topo-order HEAD.."$1") || return
              for commit in $commits; do
                if ! git merge-tree --write-tree HEAD "$commit" >/dev/null; then
                  if [ -n "$last_clean" ]; then
                    git merge "$last_clean" --no-edit || return
                  fi
                  exec git merge "$commit"
                fi
                last_clean="$commit"
              done
              if [ -n "$last_clean" ]; then
                exec git merge "$last_clean" --no-edit
              fi
            }; f'';
          # "template" = ''
          #
          # '';
        };
      };
      signing = {
        signByDefault = true;
        format = "ssh";
        key = "${sshDir}/master.pub";
      };
    };

    jujutsu = {
      enable = true;
      settings = {
        inherit (vcs) user;
      };
    };

    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings."*" = {
        AddKeysToAgent = "yes";
        IdentityFile = ssh.identities |> lib.attrNames |> map (name: "${sshDir}/${name}");
        IdentitiesOnly = "yes";

        ControlMaster = "auto";
        ControlPath = "${sshDir}/master-%r@%n:%p";
        ControlPersist = "1h";

        ServerAliveInterval = 60;

        HashKnownHosts = "yes";

        SetEnv.COLORTERM = "truecolor";
      };
    };

    gh = {
      enable = true;
      extensions = with pkgs; [
        gh-actions-lock
        gh-stack
      ];
      settings.aliases = {
        "issue export" =
          "issue view --json 'assignees,author,body,closed,closedAt,closedByPullRequestsReferences,comments,createdAt,id,isPinned,labels,milestone,number,projectItems,reactionGroups,state,stateReason,title,updatedAt,url'";
        "pr export" =
          "pr view --json 'additions,assignees,author,autoMergeRequest,baseRefName,baseRefOid,body,changedFiles,closed,closedAt,closingIssuesReferences,comments,commits,createdAt,deletions,files,fullDatabaseId,headRefName,headRefOid,headRepository,headRepositoryOwner,id,isCrossRepository,isDraft,labels,latestReviews,maintainerCanModify,mergeCommit,mergeStateStatus,mergeable,mergedAt,mergedBy,milestone,number,potentialMergeCommit,projectItems,reactionGroups,reviewDecision,reviewRequests,reviews,state,statusCheckRollup,title,updatedAt,url'";
        "discussion export" =
          "discussion view --json 'answerChosenAt,answerChosenBy,answered,author,body,category,closed,closedAt,comments,createdAt,id,labels,locked,number,reactionGroups,state,stateReason,title,updatedAt,url'";
      };
    };

    gh-dash = {
      enable = true;
      package = withGithubToken pkgs.gh-dash;
    };

    helix = {
      enable = true;
      defaultEditor = true;
    };

    ghostty = {
      enable = true;
      settings.command = nu;
    };

    zed-editor = {
      enable = true;
      package = wrapWithSecretEnv {
        pkg = pkgs-unstable.zed-editor;
        secrets.CONTEXT7_API_KEY = secretPath "context7_api_key";
      };
    };

    vscode = {
      enable = true;
      package = pkgs-unstable.vscode;
    };

    github-copilot-cli = {
      enable = true;
      package = pkgs-unstable.github-copilot-cli;
    };
    antigravity-cli = {
      enable = true;
      package = pkgs-unstable.antigravity-cli;
    };

    google-chrome = {
      enable = true;
      plasmaSupport = true; # not default yet (see https://github.com/nix-community/home-manager/issues/8949)
    };

    vesktop.enable = true;

    element-desktop.enable = true;
  };

  services = {
    ssh-agent.enable = true;
    agent-quota-timer-utils.enable = true;
    tailscale-systray.enable = true;

    flatpak = {
      enable = true;
      remotes = {
        "flathub" = "https://dl.flathub.org/repo/flathub.flatpakrepo";
      };
      packages = [
        "flathub:app/org.vinegarhq.Sober//stable"
      ];
      overrides = {
        "org.vinegarhq.Sober" = {
          Context = {
            filesystems = [
              "xdg-run/pipewire-0"
              "xdg-run/app/com.discordapp.Discord:create"
              "xdg-run/discord-ipc-0"
            ];
            devices = [
              "input"
            ];
          };
          Environment = {
            "SDL_AUDIO_DRIVER" = "pipewire";
          };
        };
      };
    };
  };

  systemd.user.services.ssh-add-master = {
    Unit = {
      Description = "Load master SSH key into ssh-agent via KWallet";
      Requires = [ "ssh-agent.service" ];
      After = [
        "graphical-session.target"
        "ssh-agent.service"
      ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      Environment = [
        "SSH_ASKPASS=${pkgs.kdePackages.ksshaskpass}/bin/ksshaskpass"
        "SSH_ASKPASS_REQUIRE=prefer"
      ];
      ExecStart = "${pkgs.openssh}/bin/ssh-add -q ${sshDir}/master";
      RemainAfterExit = true;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
