# WSL -> Windows interop. Runtime bridges only: nothing here writes to /mnt/c
# or manages Windows state.
{
  pkgs,
  lib,
  host,
  ...
}: let
  isWork = host == "wsl";

  # No browser in the distro, and no xdg-open either, so anything that opens a
  # URL (az login, gh auth) silently fails.
  #
  # explorer.exe is the obvious bridge but mis-parses long or percent-encoded
  # URLs and falls back to opening a File Explorer window — which is what
  # `az login` hit. url.dll,FileProtocolHandler is the documented entry point
  # for the default protocol handler and exits 0 (explorer.exe always exits 1).
  xdgOpenShim = pkgs.writeShellScriptBin "xdg-open" ''
    exec /mnt/c/Windows/System32/rundll32.exe url.dll,FileProtocolHandler "$1"
  '';
in {
  home.packages = lib.mkIf isWork [xdgOpenShim];

  home.sessionVariables = lib.mkIf isWork {
    BROWSER = "xdg-open";
  };
}
