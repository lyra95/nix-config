{
  config,
  lib,
  pkgs,
  ...
}: let
  mountOptions = remote:
    if remote == "gdrive"
    then [
      "--allow-other"
      "--default-permissions"
      "--umask=077"
      "--vfs-cache-mode=full"
      "--vfs-cache-max-size=10G"
      "--vfs-cache-max-age=6h"
      "--vfs-cache-min-free-space=20G"
      "--buffer-size=16M"
      "--vfs-read-ahead=128M"
      "--dir-cache-time=12h"
      "--poll-interval=1m"
    ]
    else ["--vfs-cache-mode=off"];

  mount = remote: directory: {
    Unit = {
      Description = "Mount ${remote}: in ~/Cloud/${directory}";
      ConditionPathExists = "%h/.config/rclone/rclone.conf";
    };
    Service = {
      Type = "notify";
      Environment = "PATH=/run/wrappers/bin:/run/current-system/sw/bin";
      ExecCondition = "${pkgs.gnugrep}/bin/grep -Fxq '[${remote}]' %h/.config/rclone/rclone.conf";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/Cloud/${directory}";
      ExecStart = "${lib.getExe pkgs.rclone} mount ${remote}: %h/Cloud/${directory} --config=%h/.config/rclone/rclone.conf ${lib.concatStringsSep " " (mountOptions remote)}";
      Restart = "on-failure";
      RestartSec = 30;
    };
    Install.WantedBy = ["default.target"];
  };
in {
  options.rclone.enable = lib.mkEnableOption "rclone cloud mounts";

  config = lib.mkIf config.rclone.enable {
    # Leave remote definitions and refreshed credentials in the user's rclone.conf.
    programs.rclone.enable = true;

    systemd.user.services = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      "rclone-mount:@gdrive" = mount "gdrive" "GoogleDrive";
      "rclone-mount:@dropbox" = mount "dropbox" "Dropbox";
      "rclone-mount:@onedrive" = mount "onedrive" "OneDrive";
      "rclone-mount:@icloud" = mount "icloud" "iCloud";
      "rclone-mount:@mybox" = mount "mybox" "MYBOX";
      "rclone-mount:@backblaze" = mount "backblaze" "Backblaze";
    };
  };
}
