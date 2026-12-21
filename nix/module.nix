# services.id_voomkiller: the oomkiller daemon as a system unit.
#
# The daemon kills only processes owned by the user it runs as (it compares
# /proc/<pid>'s owner with /proc/self's), so `user` decides whose processes
# are at risk: run it as the desktop user to protect the machine from that
# user's runaway builds and browsers, never as root.
self: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.id_voomkiller;
in {
  options.services.id_voomkiller = {
    enable = lib.mkEnableOption "oomkiller, which SIGKILLs `user`'s largest process once system memory use reaches 90%";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "id_voomkiller.packages.\${system}.default";
      description = "The id_voomkiller package (binary `oomkiller`).";
    };

    user = lib.mkOption {
      type = lib.types.str;
      example = "alice";
      description = "The user the daemon runs as, and so the only user whose processes it kills.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.user != "root";
        message = "services.id_voomkiller.user = \"root\" would let oomkiller kill any root process; run it as the user to protect against.";
      }
    ];

    environment.systemPackages = [cfg.package];

    # The unit keeps the name `oomkiller` it has always had.
    systemd.services.oomkiller = {
      description = "oomkiller: SIGKILL ${cfg.user}'s largest process once system memory use reaches 90%";
      wantedBy = ["multi-user.target"];
      after = ["basic.target"];
      # The daemon signals through kill(1).
      path = [pkgs.coreutils];
      # One thread is all a once-a-second check needs. Unset, id_effect's tokio runtime and
      # sysinfo's rayon pool each start one thread per core, and glibc gives every thread
      # its own malloc arena: 65 threads and 125 MB on a 32-core host (#1).
      environment = {
        TOKIO_WORKER_THREADS = "1";
        RAYON_NUM_THREADS = "1";
        MALLOC_ARENA_MAX = "2";
      };

      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        ExecStart = lib.getExe cfg.package;
        Restart = "always";
        RestartSec = "5s";

        # It reads /proc (meminfo and every process), and signals processes of
        # its own uid. Nothing else: no files, network, devices or privileges.
        NoNewPrivileges = true;
        CapabilityBoundingSet = "";
        AmbientCapabilities = "";
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        PrivateNetwork = true;
        RestrictAddressFamilies = ["AF_UNIX"];
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = ["@system-service" "~@privileged @resources"];
        UMask = "0077";
      };
    };
  };
}
