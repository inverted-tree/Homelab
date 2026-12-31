{
  config,
  hostName,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homelab.deployment;
  python = "${pkgs.python3}/bin/python3";

  env = {
    HOMELAB_HOST = hostName;
    HOMELAB_REBUILD = cfg.rebuild;
    HOMELAB_READY = cfg.ready;
    HOMELAB_GROUP = cfg.receiverGroup;
    HOMELAB_STATE_DIR = cfg.stateDir;
    HOMELAB_RUNTIME_DIR = cfg.runtimeDir;

    SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
  };
in
{
  options.homelab = {
    notifyName = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?");
      default = config.networking.hostName;
      description = "MagicDNS label for deployment notifications, or null to opt out.";
    };

    deployment = {
      stateDir = lib.mkOption {
        type = lib.types.str;
      };

      runtimeDir = lib.mkOption {
        type = lib.types.str;
      };

      receiverGroup = lib.mkOption {
        type = lib.types.str;
      };

      rebuild = lib.mkOption {
        type = lib.types.str;
      };

      ready = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Optional executable that exits zero when switching is allowed.";
      };

      notifyCommand = lib.mkOption {
        type = lib.types.str;
        readOnly = true;
        default = "${python} -I -u ${./notify.py}";
      };
    };
  };

  config = {
    system.configurationRevision = inputs.self.rev or null;

    environment.etc = {

      "homelab/version.json".text = builtins.toJSON {
        inherit (config.system) configurationRevision;
      };

      "homelab/reconcile".text = ''
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (k: v: "export ${k}=${lib.escapeShellArg v}") env)}
        exec ${python} -I -u ${./reconcile.py}
      '';
    };
  };
}
