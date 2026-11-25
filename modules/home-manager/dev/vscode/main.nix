# VS Code, built by nix and run as a Linux GUI app through WSLg.
#
# This replaces the previous arrangement, where the work host used native
# Windows VS Code (via the Remote-WSL extension) and this module merely pushed
# generated settings.json/keybindings.json onto /mnt/c and shelled out to
# code.cmd to install extensions. WSLg runs Linux GUI apps directly, so the
# editor can now live in the same closure as the toolchain it drives — which
# removes the Remote-WSL indirection rather than adding complexity.
#
# Consequences of the move:
#   * Extensions are nix-built derivations, pinned by the flake. No marketplace
#     installs at activation time.
#   * The editor sees the Linux filesystem and the nix/devshell toolchains
#     natively; no more Windows interpreter paths in settings.
#   * `code` from a WSL shell opens THIS editor, not the Windows one.
{
  pkgs,
  config,
  lib,
  host,
  ...
}: let
  isWork = host == "wsl";

  # The `code` CLI wrapper refuses to run under WSL without an interactive
  # "continue anyway? [y/N]" confirmation. That prompt also blocks the
  # home-manager activation step that shells out to `code` to reconcile
  # extensions, so the opt-out has to live on the binary itself:
  # home.sessionVariables only reaches interactive shells, not activation.
  vscodePkg = pkgs.symlinkJoin {
    name = "vscode-wsl";
    paths = [pkgs.vscode];
    nativeBuildInputs = [pkgs.makeWrapper];
    postBuild = ''
      wrapProgram $out/bin/code --set DONT_PROMPT_WSL_INSTALL 1
    '';
  };

  marketplaceExts = pkgs.vscode-utils.extensionsFromVscodeMarketplace;

  codeTelescopeExt = marketplaceExts [
    {
      publisher = "guichina";
      name = "code-telescope";
      version = "1.11.3";
      sha256 = "sha256-QElgLQDZZORhOoJrrVfH5/ZvpF5gmPW4C0qdJZJGBuw=";
    }
  ];

  autoHideExt = marketplaceExts [
    {
      publisher = "sirmspencer";
      name = "vscode-autohide";
      version = "1.0.10";
      sha256 = "sha256-8y4JvTfyYzYrlTjwYR2bJaWNVuYDI9pKLNVUxH2lJxU=";
    }
  ];

  obsidianExt = marketplaceExts [
    {
      publisher = "willasm";
      name = "obsidian-md-vsc";
      version = "1.3.0";
      sha256 = "sha256-DBHhvJHakcdwzOkEm8hoOG1Kzkit3e/pdMT75dIyKhU=";
    }
  ];

  # Shared by both hosts.
  baseExtensions = with pkgs.vscode-extensions; [
    dracula-theme.theme-dracula
    pkief.material-icon-theme
    hashicorp.terraform
    ms-python.python
    asvetliakov.vscode-neovim
    skellock.just
    jnoortheen.nix-ide
  ];

  # Personal desktop only.
  personalExtensions = with pkgs.vscode-extensions; [
    golang.go
    redhat.ansible
  ];

  # Work only. ms-vscode.powershell is deliberately NOT here: it exists in
  # nixpkgs, but it starts a PowerShell language host, and pwsh is not
  # installed in this distro — PowerShell lives on the Windows side.
  workExtensions = with pkgs.vscode-extensions; [
    ms-azuretools.vscode-bicep
  ];

  commonSettings = {
    "workbench.colorTheme" = "Dracula";
    "workbench.iconTheme" = "material-icon-theme";
    "obsidian-md-vsc.defaultVault" = "personal";
    "obsidian-md-vsc.defaultVaultPath" = "${config.home.homeDirectory}/Documents/personal";
  };

  # Carried over from the Windows profile, minus everything Windows-specific.
  # Notably dropped: python.defaultInterpreterPath, which pointed at
  # c:\Users\qlenestour\...\Python311\python.exe. Python now comes from the
  # per-project devshells, so letting the extension discover it is correct.
  workSettings = {
    "terminal.integrated.persistentSessionScrollback" = 1000;
    "terminal.integrated.scrollback" = 10000;
    "terminal.integrated.stickyScroll.enabled" = false;
    "files.watcherExclude" = {
      "**/.bloop" = true;
      "**/.metals" = true;
      "**/.ammonite" = true;
    };
    "editor.largeFileOptimizations" = false;
    "editor.lineNumbers" = "relative";
    "editor.unicodeHighlight.invisibleCharacters" = false;
    "git.enableSmartCommit" = true;
    "python.analysis.extraPaths" = [];
    "python.createEnvironment.trigger" = "off";
    "explorer.openEditors.visible" = 1;
    "zenMode.hideLineNumbers" = false;
    "terraform.validation.enableEnhancedValidation" = false;
    "diffEditor.ignoreTrimWhitespace" = false;
    "workbench.secondarySideBar.defaultVisibility" = "hidden";
    "workbench.activityBar.location" = "hidden";
    "workbench.sideBar.location" = "right";
    "github.copilot.editor.enableAutoCompletions" = true;
    "github.copilot.nextEditSuggestions.enabled" = true;
    "github.copilot.enable" = {
      "*" = false;
      "plaintext" = false;
      "markdown" = false;
      "scminput" = false;
      "python" = false;
      "html" = false;
    };
    "chat.tools.urls.autoApprove" = {
      "https://code.visualstudio.com" = true;
      "https://github.com/microsoft/vscode/wiki/*" = true;
      "https://kgateway.dev" = true;
      "https://learn.microsoft.com" = true;
      "https://*.microsoft.com" = true;
      "https://github.com/kubernetes-sigs" = true;
      "https://raw.githubusercontent.com/kubernetes-sigs" = true;
      "https://kubernetes.io" = true;
      "https://*.k8s.io" = true;
      "https://*.databricks.com" = true;
      "https://docs.solo.io" = true;
      "https://arxiv.org" = true;
    };
    "chat.tools.terminal.autoApprove" = {
      "/^python manage\\.py check$/" = {
        approve = true;
        matchCommandLine = true;
      };
      "/^git branch --show-current; git remote -v$/" = {
        approve = true;
        matchCommandLine = true;
      };
      "/^cd webapp; python manage\\.py test chatbot --verbosity=1$/" = {
        approve = true;
        matchCommandLine = true;
      };
    };
    "chat.viewSessions.orientation" = "stacked";
    "chat.mcp.gallery.enabled" = true;
    "claudeCode.preferredLocation" = "panel";
    "claudeCode.hideOnboarding" = true;
    "github-enterprise.uris" = ["https://stime.ghe.com"];
  };

  telescopeKeybindings = [
    {
      key = "ctrl+p";
      command = "code-telescope.fuzzy.file";
    }
    {
      key = "ctrl+shift+f";
      command = "code-telescope.fuzzy.wsText";
    }
  ];

  obsidianKeybindings = [
    {
      key = "ctrl+alt+o";
      command = "obsidian-md-vsc.connect-with-vault";
    }
  ];

  # The oem_plus / numpad_subtract spellings are Windows key names; VS Code
  # accepts them cross-platform, so they are kept verbatim.
  workKeybindings = [
    {
      key = "ctrl+shift+oem_plus";
      command = "workbench.action.zoomOut";
    }
    {
      key = "ctrl+numpad_subtract";
      command = "-workbench.action.zoomOut";
    }
    {
      key = "ctrl+shift+oem_plus";
      command = "-workbench.action.zoomIn";
    }
    {
      key = "escape";
      command = "extension.vim_escape";
      when = "editorTextFocus && vim.active && !inDebugRepl";
    }
    {
      key = "ctrl+shift+i";
      command = "claudeVSCodeSidebar.focus";
    }
    {
      key = "ctrl+shift+alt+win+i";
      command = "workbench.action.chat.open";
      when = "!chatSetupDisabledInWorkspace && !chatSetupHidden";
    }
    {
      key = "ctrl+alt+i";
      command = "-workbench.action.chat.open";
      when = "!chatSetupDisabledInWorkspace && !chatSetupHidden";
    }
    {
      key = "ctrl+alt+u";
      command = "claude-vscode.editor.openLast";
      when = "!config.claudeCode.useTerminal";
    }
  ];
in {
  programs.vscode = {
    enable = true;
    package = vscodePkg;
    profiles.default = {
      extensions =
        baseExtensions
        ++ codeTelescopeExt
        ++ autoHideExt
        ++ obsidianExt
        ++ (
          if isWork
          then workExtensions
          else personalExtensions
        );

      userSettings =
        commonSettings
        // (
          if isWork
          then workSettings
          else {}
        );

      keybindings =
        telescopeKeybindings
        ++ obsidianKeybindings
        ++ (
          if isWork
          then workKeybindings
          else []
        );
    };
  };

  # VS Code stores credentials (GitHub, Copilot, Azure) through the
  # freedesktop Secret Service. Nothing provided one in this distro, so logins
  # would not survive a restart. This also makes the git-credential-libsecret
  # helper configured in dev/git.nix actually functional.
  services.gnome-keyring.enable = true;
}
