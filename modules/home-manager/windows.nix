# Windows-host configuration, pushed out from WSL by an activation script.
#
# Nix cannot own files on the Windows side, so everything here is generated
# into the store and then copied onto /mnt/c — copies, never symlinks, since
# Windows cannot follow a nix-store symlink.
#
# qlenestour is not a local administrator (elevation needs the separate
# QLENESTOUR.adminpc account at an interactive UAC prompt), so everything here
# is user-scope.
{
  pkgs,
  lib,
  host,
  user,
  ...
}: let
  isWork = host == "wsl";

  winUser = "qlenestour";
  winHome = "/mnt/c/Users/${winUser}";
  distro = "nixos2";

  jsonFormat = pkgs.formats.json {};

  # winget does not resolve by name: the Windows User PATH points at the SYSTEM
  # profile's WindowsApps dir. Always call it absolute.
  winget = "${winHome}/AppData/Local/Microsoft/WindowsApps/winget.exe";
  powershell = "/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe";

  # Windows-readable scratch dir for assets (a nix store path is not).
  winAssetDir = "${winHome}/AppData/Local/nixos-wsl";

  # --- .wslconfig ----------------------------------------------------------
  # Takes effect only after `wsl --shutdown`. autoMemoryReclaim belongs under
  # [experimental]; WSL 2.5.9 rejects it in [wsl2].
  wslConfig = pkgs.writeText "wslconfig" ''
    [wsl2]
    memory=16GB
    processors=8
    swap=2GB

    [experimental]
    autoMemoryReclaim=gradual
  '';

  # --- Windows Terminal ----------------------------------------------------
  # settings.json is a sparse overlay on Terminal's built-in defaults.json, and
  # dynamic profiles (WSL, Azure, Visual Studio) are generated at launch and
  # merged by GUID.
  #
  # But "regenerated on next launch" only holds the first time: Terminal records
  # every GUID it has produced in LocalState/state.json under generatedProfiles
  # and never emits it twice. So once a rebuild overwrote settings.json with a
  # profiles.list-less file, Terminal found nothing to merge into and refused to
  # load the settings at all ("all profiles have been hidden"). profiles.list
  # must therefore carry its own entries — same GUIDs, so a dynamic profile that
  # does get generated merges into them rather than duplicating.
  #
  # Each entry spells out its own commandline rather than leaning on `source`:
  # a `source` entry whose generator does not run that launch is dropped.
  wtProfileNixos2 = "{01beda55-8868-5ae8-87b8-e02c0fef4802}";
  wtProfilePowerShell = "{61c54bbd-c2c6-5271-96e7-009a87ff44bf}";
  wtProfileCmd = "{0caa0dad-35be-5f56-a8ff-afceeeaa6101}";

  wtSettings = {
    "$schema" = "https://aka.ms/terminal-profiles-schema";
    defaultProfile = wtProfileNixos2;
    profiles = {
      defaults.font.face = "CaskaydiaCove NFM";
      list = [
        {
          guid = wtProfileNixos2;
          name = distro;
          commandline = ''C:\Windows\System32\wsl.exe -d ${distro}'';
          startingDirectory = "//wsl$/${distro}/home/${user}";
          hidden = false;
        }
        {
          guid = wtProfilePowerShell;
          name = "Windows PowerShell";
          commandline = ''C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'';
          hidden = false;
        }
        {
          guid = wtProfileCmd;
          name = "Command Prompt";
          commandline = ''C:\Windows\System32\cmd.exe'';
          hidden = false;
        }
      ];
    };

    actions = [
      {
        command = {
          action = "copy";
          singleLine = false;
        };
        id = "User.copy.644BA8F2";
      }
      {
        command = "paste";
        id = "User.paste";
      }
      {
        command = {
          action = "splitPane";
          split = "auto";
          splitMode = "duplicate";
        };
        id = "User.splitPane.A6751878";
      }
      {
        command = "find";
        id = "User.find";
      }
    ];

    keybindings = [
      {
        id = "User.copy.644BA8F2";
        keys = "ctrl+c";
      }
      {
        id = "User.find";
        keys = "ctrl+shift+f";
      }
      {
        id = "User.paste";
        keys = "ctrl+v";
      }
      {
        id = "User.splitPane.A6751878";
        keys = "alt+shift+d";
      }
    ];
  };

  wtSettingsPath = "${winHome}/AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json";

  # --- winget packages -----------------------------------------------------
  # Guarded by `winget list --id X --exact`: exit 0 = installed, 20 = absent,
  # so only a 20 triggers an install.
  #
  # Not declared: direnv / lazygit / Git / DatabricksCLI (nix already provides
  # them; the Windows copies only shadow them via appendWindowsPath), and
  # Notepad++ (installed as an MSIX that winget does not correlate to
  # Notepad++.Notepad++, so declaring it would install a second copy).
  wingetPackages = [
    "Mirantis.Lens"
    "MarkText.MarkText"
    "Postman.PostmanAgent"
  ];

  # --- Nerd font -----------------------------------------------------------
  # Installed from the flake rather than `winget --source winget-font`: winget
  # registers fonts under a package-scoped subkey only the installing package
  # can see, so Terminal reported the face as missing. The classic per-user
  # install — files in %LOCALAPPDATA%\Microsoft\Windows\Fonts plus one REG_SZ
  # per face directly under HKCU\...\Fonts — is what ordinary apps resolve.
  caskaydiaFont = pkgs.nerd-fonts.caskaydia-cove;
  caskaydiaDir = "${caskaydiaFont}/share/fonts/truetype/NerdFonts/CaskaydiaCove";
  winFontDir = "${winHome}/AppData/Local/Microsoft/Windows/Fonts";

  registerFontsPs1 = pkgs.writeText "register-fonts.ps1" ''
    $ErrorActionPreference = 'Stop'
    $dst = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $key = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
    if (-not (Test-Path $key)) { New-Item -Path $key -Force | Out-Null }

    Get-ChildItem -Path $dst -Filter 'CaskaydiaCoveNerdFontMono-*.ttf' | ForEach-Object {
      $style = ($_.BaseName -split '-')[-1]
      $style = [regex]::Replace($style, '(?<!^)([A-Z])', ' $1')
      # ExtraLight / SemiBold / SemiLight are single weight tokens in the font's
      # own name table, so undo the split for those three.
      $style = $style -replace 'Extra Light', 'ExtraLight' `
                      -replace 'Semi Bold', 'SemiBold' `
                      -replace 'Semi Light', 'SemiLight'
      New-ItemProperty -Path $key -Name "CaskaydiaCove NFM $style (TrueType)" `
        -Value $_.FullName -PropertyType String -Force | Out-Null
    }
  '';

  winRegisterFontsPs1Path = "${winAssetDir}/register-fonts.ps1";

  # --- Ghostty shortcut ----------------------------------------------------
  # The one NixOS-WSL generated hardcoded a /nix/store path that changes on
  # every Ghostty update and took its icon from a Temp dir. This points at the
  # per-user profile path, which is stable, and is independent of
  # wsl.startMenuLaunchers (now off).
  ghosttyIco =
    pkgs.runCommand "ghostty-ico" {
      nativeBuildInputs = [pkgs.imagemagick];
    } ''
      magick ${pkgs.ghostty}/share/icons/hicolor/256x256/apps/com.mitchellh.ghostty.png \
        -define icon:auto-resize=256,128,64,48,32,16 $out
    '';

  # Launched from a cold WSL, wslg.exe boots the distro and runs the command as
  # soon as init is up — but WSLg's Wayland socket is published by the separate
  # system distro a moment later. Ghostty then finds no Wayland display, falls
  # back to the not-yet-ready Xwayland, and dies in EGL ("failed to create dri2
  # screen" / no usable OpenGL context). Waiting for the socket is enough; there
  # is no missing GPU capability, the renderer just lands on llvmpipe.
  ghosttyLauncher = pkgs.writeShellScriptBin "ghostty-wslg" ''
    sock="''${XDG_RUNTIME_DIR:-/run/user/$UID}/''${WAYLAND_DISPLAY:-wayland-0}"
    # Builtins and absolute paths only: wslg.exe hands the command a near-empty
    # PATH, so seq/sleep/id would not resolve. ~15s ceiling — a cold distro
    # reaches the socket in ~1-3s, and a hang must not leave an invisible
    # process behind.
    for _ in {1..150}; do
      [ -S "$sock" ] && break
      ${pkgs.coreutils}/bin/sleep 0.1
    done
    exec /etc/profiles/per-user/${user}/bin/ghostty "$@"
  '';

  ghosttyShortcutPs1 = pkgs.writeText "mk-ghostty-shortcut.ps1" ''
    $ErrorActionPreference = 'Stop'
    $ws  = New-Object -ComObject WScript.Shell
    $lnk = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Ghostty (WSL).lnk'
    $s   = $ws.CreateShortcut($lnk)
    $s.TargetPath       = 'C:\Program Files\WSL\wslg.exe'
    $s.Arguments        = '-d ${distro} --cd "~" -- /etc/profiles/per-user/${user}/bin/ghostty-wslg'
    $s.WorkingDirectory = 'C:\Windows\System32'
    $s.IconLocation     = (Join-Path $env:LOCALAPPDATA 'nixos-wsl\ghostty.ico') + ',0'
    $s.WindowStyle      = 7
    $s.Description      = 'Ghostty (${distro})'
    $s.Save()
  '';

  winShortcutPs1Path = "${winAssetDir}/mk-ghostty-shortcut.ps1";

  # --- Browser bridge ------------------------------------------------------
  # No browser in the distro: interactive auth goes through Windows Firefox.
  # Linux apps that open a URL call xdg-open, which is not installed either, so
  # they would fail silently. explorer.exe hands the URL to the Windows default
  # browser; it returns non-zero even on success, hence the `|| true`.
  xdgOpenShim = pkgs.writeShellScriptBin "xdg-open" ''
    /mnt/c/Windows/explorer.exe "$@" || true
  '';
in {
  home.packages = lib.mkIf isWork [xdgOpenShim ghosttyLauncher];

  home.sessionVariables = lib.mkIf isWork {
    BROWSER = "xdg-open";
  };

  home.activation = lib.mkIf isWork {
    windowsSync = lib.hm.dag.entryAfter ["writeBoundary"] ''
      install -Dm644 ${wslConfig} "${winHome}/.wslconfig"
      install -Dm644 ${jsonFormat.generate "windows-terminal-settings.json" wtSettings} "${wtSettingsPath}"
      install -Dm644 ${ghosttyIco} "${winAssetDir}/ghostty.ico"
      install -Dm644 ${ghosttyShortcutPs1} "${winShortcutPs1Path}"
      install -Dm644 ${registerFontsPs1} "${winRegisterFontsPs1Path}"

      for f in ${caskaydiaDir}/CaskaydiaCoveNerdFontMono-*.ttf; do
        [ -f "$f" ] || continue
        install -Dm644 "$f" "${winFontDir}/$(basename "$f")"
      done

      wg="${winget}"
      if [ -x "$wg" ]; then
        for id in ${lib.concatStringsSep " " wingetPackages}; do
          if ! "$wg" list --id "$id" --exact --disable-interactivity >/dev/null 2>&1; then
            "$wg" install --id "$id" --exact --scope user --silent \
              --accept-package-agreements --accept-source-agreements \
              --disable-interactivity >/dev/null 2>&1 || true
          fi
        done
      fi

      ps="${powershell}"
      if [ -x "$ps" ]; then
        "$ps" -NoProfile -NonInteractive -ExecutionPolicy Bypass \
          -File 'C:\Users\${winUser}\AppData\Local\nixos-wsl\mk-ghostty-shortcut.ps1' \
          >/dev/null 2>&1 || true

        "$ps" -NoProfile -NonInteractive -ExecutionPolicy Bypass \
          -File 'C:\Users\${winUser}\AppData\Local\nixos-wsl\register-fonts.ps1' \
          >/dev/null 2>&1 || true
      fi
    '';
  };
}
