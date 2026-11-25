{pkgs, ...}: {
  home.packages = with pkgs; [
    claude-code
    azure-cli
    databricks-cli
    azure-storage-azcopy
    kubectl
    github-copilot-cli
    bind
    cloud-init
    proxmox-auto-install-assistant
    sops
    age
    openssl
  ];

  # Supplies the podman package itself (services.podman.package is not nullable),
  # so it must not also be listed in home.packages above.
  # Writes ~/.config/containers/{policy,registries,storage,containers}.conf.
  services.podman = {
    enable = true;
    settings.policy = {
      default = [{type = "insecureAcceptAnything";}];
    };
  };
}
