{ pkgs, hostName, ... }:
{
  nixpkgs.hostPlatform.system = "aarch64-darwin";

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    ibm-plex
  ];

  homebrew = {
    # Allow Nix to manage Homebrew packages
    enable = true;

    # Set up Homebrew's environment and shell completions
    enableBashIntegration = true;
    enableZshIntegration = true;

    brews = [
      "act"
      "atuin"
      "age"
      "bash"
      "bat"
      "bear"
      "btop"
      "curl"
      "clang-format"
      "dune"
      "elvish"
      "findutils"
      "fzf"
      "glib"
      "gpg"
      "helix"
      "hugo"
      "just"
      "lazygit"
      "lua"
      "lua-language-server"
      "make"
      "neovim"
      "ninja"
      "nmap"
      "ocaml"
      "opam"
      "opentofu"
      "pi-coding-agent"
      "podman"
      "python"
      "qemu"
      "ripgrep"
      "rsync"
      "ruff"
      "rustup"
      "sops"
      "starship"
      "syncthing"
      "tailscale"
      "tmux"
      "tree"
      "typst"
      "typstyle"
      "uv"
      "wget"
      "zoxide"
    ];
    casks = [
      "affinity-photo"
      "alt-tab"
      "autodesk-fusion"
      "bambu-studio"
      "etcher"
      "discord"
      "linear"
      "loop"
      "obs"
      "obsidian"
      "orcaslicer"
      "plex"
      "plexamp"
      "proton-mail-bridge"
      "protonvpn"
      "raycast"
      "rex-app"
      "signal"
      "spotify"
      "steam"
      "tailscale-app"
      "vlc"
      "wezterm"
      "whatsapp"
      "zen"
      "zotero"
    ];
    taps = [ ];

    # Verify that the lists above are exhaustive
    onActivation.cleanup = "check";
  };

  networking = {
    inherit hostName;
    computerName = "Lukas’s MacBook Pro";

    applicationFirewall = {
      enable = true;

      # Allow explicitly permitted incoming connections
      blockAllIncoming = false;
      # Whitelist builtin software
      allowSigned = true;
      # Require approval for downloaded signed apps
      allowSignedApp = false;

      # Ignore unsolicited network probes
      enableStealthMode = true;
    };
  };

  nix = {
    settings = {
      # Restrict Nix-daemon access to admin accounts
      allowed-users = [
        "root"
        "@admin"
      ];
    };

    # Periodically deduplicate the Nix store
    optimise.automatic = true;

    # Delete old (> 30d) store paths
    gc = {
      automatic = true;
      options = "--delete-older-than 30d";
    };
  };

  nixpkgs.config.allowUnfree = true;

  programs = {
    # Mac AppStore apps; format is "description" = id
    mas = {
      enable = true;
      update = false;
      cleanup = false;

      packages = {
        "Book Tracker" = 1496543317;
        "Logic Pro" = 1615087040;
        "Mela" = 1568924476;
        "Reeder" = 6475002485;
        "Xcode" = 497799835;
      };
    };
  };

  security = {
    pam.services.sudo_local = {
      # Enable managing PAM with Nix
      enable = true;
      # Enable reattaching a program to the user’s bootstrap session
      touchIdAuth = true;
      # Enable Touch ID with sudo
      reattach = true;
    };
  };

  system = {
    primaryUser = "lukas";

    defaults = {
      dock = {
        autohide = true;
        show-recents = false;
        minimize-to-application = true;
        scroll-to-open = true;

        # Explicitly order persistent apps
        persistent-apps = [
          # System apps
          "/System/Applications/Apps.app"
          "/System/Applications/System Settings.app"

          # Separator
          { spacer.small = true; }

          # Third-party apps
          "/Applications/Zen.app"
          "/System/Applications/Mail.app"
          "/System/Applications/Reminders.app"
          "/Applications/Signal.app"
          "/Applications/Obsidian.app"
        ];

        # Prevent automatic rearrangement of Spaces
        mru-spaces = false;
      };

      finder = {
        AppleShowAllExtensions = true;
        AppleShowAllFiles = true;
        # Supress extension-change warnings
        FXEnableExtensionChangeWarning = false;
        # Default to list view
        FXPreferredViewStyle = "Nlsv";
        # Remove items in trash after 30 days
        FXRemoveOldTrashItems = true;
        # Keep folders above files when sorting by name
        _FXSortFoldersFirst = true;
        # Display the full POSIX path in Finder's title bar
        _FXShowPosixPathInTitle = true;
        # New Finder windows default to $HOME
        NewWindowTarget = "Home";
        # Allow quitting Finder
        QuitMenuItem = true;
        # Show path breadcrumbs
        ShowPathbar = true;
        # Show item/disk space stats
        ShowStatusBar = true;
      };

      # Disable guest login
      loginwindow.GuestEnabled = false;

      NSGlobalDomain = {
        # Enable dark mode
        AppleInterfaceStyle = "Dark";
        AppleInterfaceStyleSwitchesAutomatically = false;
        # Adjust scroll bar behavior
        AppleScrollerPagingBehavior = true;
        AppleShowScrollBars = "WhenScrolling";
        # Disable unnecessary text replacements
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;
        NSAutomaticSpellingCorrectionEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticInlinePredictionEnabled = false;
        # Default to local storage for newly saved documents
        NSDocumentSaveNewDocumentsToCloud = false;
      };

      desktopservices = {
        # Supress writing .DS_Store files
        DSDontWriteNetworkStores = true;
        DSDontWriteUSBStores = true;
      };
    };

    # Do not change this
    stateVersion = 7;
  };
}
