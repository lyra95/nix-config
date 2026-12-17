{
  config,
  lib,
  pkgs,
  ...
}: {
  options = {
    git.enable = lib.mkEnableOption "enable git";
    git.wsl = lib.mkEnableOption "use git.exe instead of git in symlinked repo";
  };

  config = lib.mkIf config.git.enable {
    home.packages = with pkgs; [
      git-lfs
      gh
    ];

    # todo: add gpg signing
    programs.git = {
      enable = true;
      lfs.enable = true;
      settings.user.name = "jo";
      settings.user.email = "95hyouka@gmail.com";
      settings.credential."https://github.com".helper = "!gh auth git-credential";

      settings.alias = {
        # Prettier `git log`
        lg = "log --color --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
        rb = "rebase --interactive";
        last = "show HEAD";
        oops = "commit -a --amend --no-edit";
        fp = "push --force";
        pu = "!git push --set-upstream origin \"$(git rev-parse --abbrev-ref HEAD)\"";
        ig = "!vim \"$(git rev-parse --show-toplevel)/.gitignore\"";
        gc-all = "gc -q --prune --aggressive --keep-largest-pack --force";
      };

      settings.push.autoSetupRemote = true;
      settings.init.defaultBranch = "main";
      settings.merge.conflictstyle = "diff3";
    };

    programs.delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        navigate = true;
        line-numbers = true;
        hyperlinks = true;
        side-by-side = true;
        colorMoved = "default";
      };
    };

    programs.git.package = lib.mkIf config.git.wsl (pkgs.writeShellApplication {
      name = "git";
      runtimeInputs = [pkgs.git pkgs.coreutils];
      text = ''
        is_windows_symlinked_repo() {
        	[[ "$(readlink -f .)" =~ /mnt/(c|d|e)($|/) ]]
        }

        if is_windows_symlinked_repo; then
        	git.exe "$@"
        else
        	git "$@"
        fi
      '';
    });
  };
}
