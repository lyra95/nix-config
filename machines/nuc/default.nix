{
  config,
  hostName,
  defaultUserName,
  ...
}: {
  imports = [
    ./generated/configuration.nix
  ];

  k3s = {
    enable = true;
    user = defaultUserName;
  };

  age.secrets.tailscale-authkey.file = ./tailscale_authkey.age;
  tailscale = {
    enable = true;
    inherit hostName;
    authKeyFile = config.age.secrets.tailscale-authkey.path;
  };

  xrdp.enable = true;

  programs.firefox.enable = true;
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
  };
}
