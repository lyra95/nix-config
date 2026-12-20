{
  inputs,
  nixosModules,
  hostName,
  defaultUserName,
  pkgs,
}: let
  coreModules = {
    age = inputs.agenix.nixosModules.age;
    i18n = {
      # Select internationalisation properties.
      i18n.defaultLocale = "en_US.UTF-8";

      i18n.extraLocaleSettings = {
        LC_ADDRESS = "en_US.UTF-8";
        LC_IDENTIFICATION = "en_US.UTF-8";
        LC_MEASUREMENT = "en_US.UTF-8";
        LC_MONETARY = "en_US.UTF-8";
        LC_NAME = "en_US.UTF-8";
        LC_NUMERIC = "en_US.UTF-8";
        LC_PAPER = "en_US.UTF-8";
        LC_TELEPHONE = "en_US.UTF-8";
        LC_TIME = "en_US.UTF-8";
      };
    };

    system = {
      documentation.nixos.enable = false;
      networking.hostName = hostName;
      networking.networkmanager.enable = true;
      programs.fuse = {
        enable = true;
        userAllowOther = true;
      };
      time.timeZone = "Asia/Seoul";
      # Allow unfree packages
      #   nixpkgs.config.allowUnfree = true;

      nix.settings.experimental-features = ["nix-command" "flakes"];

      # List packages installed in system profile. To search, run:
      # $ nix search wget
      environment.systemPackages = with pkgs; [git vim htop];

      environment.variables.EDITOR = "vim";
      bug-fix.fix-logind-race-condition = true;
    };

    superUser = {
      users.users.${defaultUserName} = {
        isNormalUser = true;
        description = "default user";
        extraGroups = ["networkmanager" "wheel"];
      };
      security.sudo.extraRules = [
        {
          users = [defaultUserName];
          commands = [
            {
              command = "ALL";
              options = ["NOPASSWD"];
            }
          ];
        }
      ];
    };

    importAll = {
      imports = [
        nixosModules.default
      ];
    };
  };
in {
  imports = builtins.attrValues coreModules;
}
