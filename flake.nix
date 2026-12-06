{
  description = "Studium: Emacs configuration";

  outputs = { self }: {
    homeManagerModules.default =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.programs.studium;
      in
      {
        options.programs.studium = {
          enable = lib.mkEnableOption "Studium Emacs config checkout";
          url = lib.mkOption {
            type = lib.types.str;
            default = "https://github.com/joshuablais/studium-emacs.git";
          };
          pushUrl = lib.mkOption {
            type = lib.types.str;
            default = "git@github.com:joshuablais/studium-emacs.git";
          };
          extraPackages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = "External programs the config shells out to.";
          };
        };

        config = lib.mkIf cfg.enable {
          home.packages = cfg.extraPackages;

          home.activation.studium = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
            dir="${config.xdg.configHome}/emacs"
            git=${lib.getExe pkgs.git}
            [ -L "$dir" ] && run rm "$dir"
            if [ ! -e "$dir" ]; then
              if run "$git" clone ${lib.escapeShellArg cfg.url} "$dir"; then
                run "$git" -C "$dir" remote set-url --push origin ${lib.escapeShellArg cfg.pushUrl}
              else
                echo "studium: clone failed (offline?), will retry next switch" >&2
              fi
            elif [ ! -d "$dir/.git" ]; then
              echo "studium: $dir exists and is not a git checkout, not touching it" >&2
            fi
          '';
        };
      };
  };
}
