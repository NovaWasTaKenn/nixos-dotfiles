{
  config,
  pkgs,
  user,
  ...
}: let
  # The work box (quentin-pro) commits as the adm_ account; the personal desktop
  # (quentin) keeps the Outlook one.
  email =
    if user == "quentin-pro"
    then "adm_quentin.lenestour@mousquetaires.com"
    else "quentin.le-nestour@outlook.com";
in {
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "quentin";
        inherit email;
      };
      push = {
        autoSetupRemote = true;
      };
      credential.helper = "${pkgs.git.override {withLibsecret = true;}}/bin/git-credential-libsecret";
      init.defaultBranch = "main";
      safe.directory = "/home/${user}/.dotfiles";
    };
  };
}
