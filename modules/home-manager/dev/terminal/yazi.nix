{
  config,
  pkgs,
  lib,
  ...
}: {
  home.packages = with pkgs; [yazi];
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    # home.stateVersion (24.11) is below 26.05, so the default is still the
    # legacy "yy". Pin it so the wrapper name doesn't change under us when
    # stateVersion is eventually bumped.
    shellWrapperName = "yy";
    settings = {
      yazi = {
        log = {
          enabled = false;
        };
        manager = {
          ratio = [2 4 3];
          show_hidden = true;
          sort_by = "modified";
          sort_dir_first = true;
          sort_reverse = true;
        };
      };
    };
  };
}
