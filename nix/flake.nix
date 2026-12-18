{
  description = "Angus' nix-darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:LnL7/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
      nix-homebrew,
      ...
    }:
    let
      configuration =
        { pkgs, ... }:
        {
          # List packages installed in system profile. To search by name, run:
          # $ nix-env -qaP | grep wget
          environment.systemPackages = [
            # Shell & terminal
            pkgs.bash
            pkgs.btop
            pkgs.fd
            pkgs.fzf
            pkgs.jq
            pkgs.ripgrep
            pkgs.sesh
            pkgs.starship
            pkgs.tmux
            pkgs.zoxide

            # Git
            pkgs.gh
            pkgs.git
            pkgs.git-lfs
            pkgs.lazygit
            pkgs.stow

            # Editors
            pkgs.neovim

            # Languages & runtimes
            pkgs.bun
            pkgs.go
            pkgs.lua
            # Standalone Node for MCP servers launched with a bare `node`, such
            # as the REA plugin. Projects still pin their own through mise; this
            # is what the mise shim falls through to outside them. REA accepts
            # only 22.23.4+, 24.22.1+ or 26.12.1+, so keep it on the LTS line.
            pkgs.nodejs
            pkgs.pnpm
            pkgs.typescript
            pkgs.yarn

            # Language servers
            pkgs.bash-language-server
            pkgs.gopls
            pkgs.lua-language-server
            pkgs.marksman
            pkgs.nil
            pkgs.svelte-language-server
            pkgs.tailwindcss-language-server
            pkgs.taplo
            pkgs.terraform-ls
            pkgs.vscode-langservers-extracted # eslint, json, html, css
            pkgs.vtsls
            pkgs.yaml-language-server

            # Linters
            pkgs.biome
            pkgs.golangci-lint
            pkgs.markdownlint-cli2
            pkgs.shellcheck
            # TEMP: statix 0.5.8-unstable-2026-06-28 has a broken snapshot test
            # (useless_has_attr) and isn't in the binary cache yet, so it builds
            # from source and fails its checkPhase. Skip checks until a good
            # build is cached upstream, then drop this override.
            (pkgs.statix.overrideAttrs (_: {
              doCheck = false;
            }))
            pkgs.tflint

            # Formatters
            pkgs.gofumpt
            pkgs.gotools # goimports
            pkgs.nixfmt
            pkgs.prettier
            pkgs.shfmt
            pkgs.stylua

            # Reverse engineering: the native provider for the REA Claude Code
            # plugin (claude/.claude/settings.json). REA needs Ghidra 12.2+ on
            # JDK 25+. nixpkgs builds Ghidra from source, so this package ships
            # the arm64 decompiler that the upstream release zip leaves out.
            pkgs.ghidra
            pkgs.jdk25

            # Cloud & infra
            pkgs.bore-cli
            pkgs.dbmate
            pkgs.devbox
            pkgs.direnv
            pkgs.google-cloud-sdk
            pkgs.grpcurl
            pkgs.ngrok
            pkgs.redis
            pkgs.supabase-cli
            pkgs.tenv

            # Apps
            pkgs.chatgpt
            pkgs.gcalcli
            # Gmail backup. The nightly pull runs on morty, but the OAuth dance
            # has to happen where there is a browser, and that is here.
            pkgs.gyb
            pkgs.obsidian
            # paseo: the CLI comes from the `paseo` cask below, not nixpkgs, so
            # that `paseo` on PATH is the same build as Paseo.app. See the cask
            # comment for why keeping both is not an option.
            pkgs.pi-coding-agent
            pkgs.postman
            pkgs.slack
            pkgs.linear

            # macOS / system
            pkgs.aerospace
            pkgs.claude-code
            pkgs.codex
            pkgs.desktoppr
            pkgs.ffmpeg
            pkgs.m1ddc
            pkgs.mise
            pkgs.sketchybar
          ];

          # --- Tailscale: remote access mesh (reach the NAS from this laptop) ---
          # Runs tailscaled as a launchd daemon (utun interface, no GUI app or
          # system extension needed). After deploy, run once:
          #   sudo tailscale up
          services.tailscale.enable = true;

          launchd.user.agents.sketchybar = {
            serviceConfig = {
              Label = "sketchybar";
              ProgramArguments = [ "${pkgs.sketchybar}/bin/sketchybar" ];
              KeepAlive = true;
              RunAtLoad = true;
              EnvironmentVariables.PATH = "/run/current-system/sw/bin:/usr/bin:/bin:/opt/homebrew/bin";
              StandardOutPath = "/tmp/sketchybar.log";
              StandardErrorPath = "/tmp/sketchybar.log";
            };
          };

          # Drive the external monitor's brightness from a curve of anchors.
          # Runs periodically (not a daemon), reading the curve from the script
          # in ~/.config/scripts. MAX through daylight, EVENING on at sunset,
          # then a slide down to MIN by WIND_DOWN, held until WAKE.
          launchd.user.agents.adaptive-brightness = {
            serviceConfig = {
              Label = "adaptive-brightness";
              ProgramArguments = [
                "${pkgs.python3}/bin/python3"
                "/Users/angusbuick/.config/scripts/adaptive-brightness"
              ];
              RunAtLoad = true;
              StartInterval = 300; # every 5 minutes
              EnvironmentVariables = {
                PATH = "/run/current-system/sw/bin:/usr/bin:/bin";
                ADAPTIVE_LAT = "51.5074";
                ADAPTIVE_LON = "-0.1278";
                ADAPTIVE_MAX = "100";
                ADAPTIVE_EVENING = "35";
                ADAPTIVE_MIN = "5";
                ADAPTIVE_WAKE = "07:00";
                ADAPTIVE_WIND_DOWN = "21:30";
                ADAPTIVE_FADE = "60";
              };
              StandardOutPath = "/tmp/adaptive-brightness.log";
              StandardErrorPath = "/tmp/adaptive-brightness.log";
            };
          };

          environment.variables = {
            # Where the REA plugin's MCP server finds Ghidra and its JDK. The
            # server inherits Claude Code's environment, so these must be set for
            # every shell, not only interactive ones. Store paths are fine here:
            # each rebuild rewrites them, so a restart picks up the new build.
            GHIDRA_INSTALL_DIR = "${pkgs.ghidra}/lib/ghidra";
            JAVA_HOME = "${pkgs.jdk25.home}";

            # Node's dual-stack connect gives each address 250 ms, then aborts
            # it. Over a distant VPN a TCP connect takes longer (263 ms to
            # registry.npmjs.org on 2026-12-02) and the VPN silently drops the
            # IPv6 addresses DNS lists first, so every attempt was cut off and
            # npm failed with ETIMEDOUT after ~80 s. A 1 s budget per address,
            # trying IPv4 first, fixes that and keeps the IPv6 fallback. Needs
            # Node 22.1+ (or 20.13+): older Node refuses to start with these.
            NODE_OPTIONS = "--network-family-autoselection-attempt-timeout=1000 --dns-result-order=ipv4first";
          };

          # Set up environment variables for pkg-config
          # environment.variables = {
          #   PKG_CONFIG_PATH = "${pkgs.pixman}/lib/pkgconfig:${pkgs.cairo}/lib/pkgconfig:${pkgs.pango}/lib/pkgconfig";
          # };

          homebrew = {
            enable = true;
            onActivation.cleanup = "zap";
            brews = [
              "tree-sitter-cli"
              "pkg-config"
              "cairo"
              "pango"
              "libpng"
              "jpeg"
              "giflib"
              "librsvg"
              "uv"
            ];
            casks = [
              "ghostty"
              "logi-options+"
              "figma"
              "spotify"
              "google-chrome"
              # CodeRabbit CLI - the local pre-push review pass that the ship
              # skill runs before anything leaves the machine. Cask rather than
              # nixpkgs because nixpkgs has no package for it; this cask is the
              # vendor's own distribution. The binary is inert until
              # `coderabbit auth login` has run on the machine, so carrying it
              # on a Mac with no work checkouts costs nothing.
              "coderabbit"
              # 1Password: cask rather than nixpkgs `_1password-gui`, which does
              # support aarch64-darwin. Two reasons. (1) The macOS app must live
              # in /Applications for browser integration and Touch ID unlock;
              # nix installs to the store and symlinks, which 1Password's
              # signature/path checks don't reliably accept. (2) The cask is
              # auto_updates - for a password manager, shipping its own security
              # fixes beats waiting on a flake bump. nixpkgs currently lags:
              # gui 8.12.30 vs 8.12.33, cli 2.34.1 vs 2.38.1 (checked 2026-08-14).
              "1password"
              "1password-cli"
              # Paseo desktop client - the thing that drives `pi` on morty from
              # this laptop, and the desktop half of the phone workflow in
              # wiki/concepts/infra/paseo-agent-supervisor.md.
              #
              # Cask rather than `pkgs.paseo`, and `pkgs.paseo` is deliberately
              # gone from systemPackages above. The cask symlinks its own CLI to
              # $HOMEBREW_PREFIX/bin/paseo, and .zshrc prepends
              # /run/current-system/sw/bin, so having both means the app is one
              # version and the `paseo` you type is another - nixpkgs is on
              # 0.9.1, the cask on 0.10.2, and 0.9.1 is the build whose
              # `daemon start`/`daemon run` are broken by a missing entry point.
              # One paseo on the box, matching the app.
              #
              # ⚠️ `onActivation.cleanup = "zap"` above: if this line is ever
              # removed, the zap trashes ~/.paseo - the daemon keypair and every
              # pairing. Copy it out first.
              "paseo"
              # Rex terminal/multiplexer, on trial alongside Ghostty + tmux.
              # Cask rather than Rex's own Nix flake, which ships only the CLI
              # on macOS. Like paseo above, the cask links its bundled `rex`
              # CLI into $HOMEBREW_PREFIX/bin, so the CLI always matches the
              # auto-updating app; a Nix copy would shadow it via .zshrc PATH.
              "rex-app"
              "superwhisper"
              # Kiwix - offline reader for the Wikipedia, iFixit and Gutenberg
              # ZIMs on the grab-bag drive (kiwix/ on the COLD volume), for a
              # power cut. Installed ahead of time because it can't be
              # downloaded once the power is out. Cask because nixpkgs' `kiwix`
              # is the Linux-only Qt app; this is Kiwix's own macOS app.
              "kiwix"
            ];
          };
          system = {
            activationScripts.postActivation.text = ''
              sudo -u angusbuick ${pkgs.desktoppr}/bin/desktoppr /Users/angusbuick/dotfiles/wallpapers/custom-bg-2.png
              # Turn the display off after 60 min idle (both AC and battery).
              /usr/bin/pmset -a displaysleep 60
            '';
            defaults = {
              dock = {
                autohide = true;
                orientation = "left";
                showMissionControlGestureEnabled = false;
                persistent-apps = [
                  "/Applications/Google Chrome.app"
                  "${pkgs.obsidian}/Applications/Obsidian.app"
                  "/Applications/Spotify.app"
                  "/Applications/Figma.app"
                  "/Applications/ChatGPT.app"
                  "/Applications/Ghostty.app"
                ];
              };
              trackpad.TrackpadThreeFingerDrag = false;
              trackpad.TrackpadThreeFingerVertSwipeGesture = 0;
              WindowManager.EnableStandardClickToShowDesktop = false;
              NSGlobalDomain = {
                KeyRepeat = 2;
                AppleInterfaceStyle = "Dark";
                _HIHideMenuBar = true;
              };
              CustomUserPreferences = {
                NSGlobalDomain = {
                  AppleReduceDesktopTinting = true;
                  NSUserKeyEquivalents = {
                    Minimize = "\\~\\$\\^\\@m";
                  };
                };
                # AeroSpace owns window and workspace management, so the native
                # Mission Control overlay is redundant and steals ctrl+up from it.
                # 32 is the symbolic hotkey id for "Mission Control".
                "com.apple.symbolichotkeys" = {
                  AppleSymbolicHotKeys = {
                    "32" = {
                      enabled = false;
                    };
                  };
                };
              };
            };
            primaryUser = "angusbuick";
            # Set Git commit hash for darwin-version.
            configurationRevision = self.rev or self.dirtyRev or null;
            # Used for backwards compatibility, please read the changelog before changing.
            # $ darwin-rebuild changelog
            stateVersion = 6;
          };

          # Necessary for using flakes on this system.
          nix.settings.experimental-features = "nix-command flakes";

          # Touch ID for sudo, so passwords are rarely typed into a terminal.
          # reattach (pam_reattach) is what makes Touch ID work inside tmux.
          security.pam.services.sudo_local = {
            touchIdAuth = true;
            reattach = true;
          };

          # Enable alternative shell support in nix-darwin.
          # programs.fish.enable = true;

          # The platform the configuration will be used on.
          nixpkgs.hostPlatform = "aarch64-darwin";

          # Allow unfree packages
          nixpkgs.config.allowUnfree = true;

          # ⚠️ TEMPORARY WORKAROUND (2026-11-09), uncommitted on purpose.
          # dotnetCorePackages.dotnet_9.vmr.aarch64-darwin has been failing on
          # Hydra since 2026-11-06 (dep failure in swift-build), so nothing is
          # in the binary cache and marksman compiles the whole .NET VMR from
          # source locally - hours per lock bump. The prebuilt runtime gives up
          # source-build CVE propagation into .NET, so drop this as soon as that
          # Hydra job is green again.
          nixpkgs.overlays = [
            (final: prev: {
              dotnetCorePackages = prev.dotnetCorePackages.overrideScope (
                f: p: {
                  sdk_9_0 = p.sdk_9_0-bin;
                  runtime_9_0 = p.runtime_9_0-bin;
                }
              );
            })
          ];
        };
    in
    {
      # Build darwin flake using:
      # $ darwin-rebuild build --flake .#macbook
      darwinConfigurations."macbook" = nix-darwin.lib.darwinSystem {
        modules = [
          configuration
          ./modules/nix-store.nix
          ./modules/dev-caches.nix
          nix-homebrew.darwinModules.nix-homebrew
          {
            nix-homebrew = {
              # Install Homebrew under the default prefix
              enable = true;

              # No Intel (/usr/local) prefix: nothing here is x86-only, and Rosetta
              # isn't installed, so it only produced an empty prefix and a warning.
              enableRosetta = false;

              # User owning the Homebrew prefix
              user = "angusbuick";

            };
          }
        ];
      };
    };
}
