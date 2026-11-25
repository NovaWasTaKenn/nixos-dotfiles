{
  programs.ssh = {
    enable = true;

    # Without this the module emits an unconditional deprecation warning and
    # injects its own `Host *` defaults, which the hand-written config never had.
    enableDefaultConfig = false;

    # `settings` supersedes the now-deprecated `matchBlocks`: keys are upstream
    # OpenSSH directive names, and the attribute name becomes the `Host` line.
    settings = {
      # Work: Azure DevOps
      "ssh.dev.azure.com" = {
        HostName = "ssh.dev.azure.com";
        IdentityFile = "~/.ssh/id_rsa";
        IdentitiesOnly = true;
      };

      # Personal GitHub account, over 443 to get past the corporate egress filter.
      # The dotfiles submodule URLs in .gitmodules resolve through this alias.
      "github-perso" = {
        HostName = "ssh.github.com";
        IdentityFile = "~/.ssh/id_novaWasTakenn";
        IdentitiesOnly = true;
        KexAlgorithms = ["ecdh-sha2-nistp521"];
        Port = 443;
      };
    };
  };
}
