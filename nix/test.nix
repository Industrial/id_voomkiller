# The module on a VM: the unit runs as its user, leaves it alone below the
# threshold, and kills that user's largest process above it.
self: {
  name = "id_voomkiller";

  nodes.machine = {
    imports = [self.nixosModules.default];
    virtualisation.memorySize = 1024;
    # More than one core, so a thread pool sized by core count would show (#1).
    virtualisation.cores = 4;
    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
    };
    services.id_voomkiller = {
      enable = true;
      user = "alice";
    };
  };

  testScript = ''
    machine.wait_for_unit("oomkiller.service")

    with subtest("runs as the configured user"):
        machine.succeed("test \"$(ps -o user= -C oomkiller)\" = alice")

    with subtest("a few threads, whatever the core count"):
        machine.succeed("test \"$(nproc)\" -ge 4")
        machine.succeed("test \"$(ps -o nlwp= -C oomkiller)\" -le 4")

    with subtest("below the threshold nothing is killed"):
        # Transient units, not `su … &`: a background job of a finished su
        # session may not survive it, which made this test flaky.
        machine.succeed("systemd-run --uid=alice --unit=idle sleep 600")
        machine.sleep(3)
        # -f: started by systemd-run, its comm is the truncated path, not "sleep".
        machine.succeed("pgrep -u alice -f 'sleep 600'")
        machine.fail("journalctl -u oomkiller | grep -q 'Killed process'")

    with subtest("above the threshold alice's largest process is killed"):
        # tail holds everything it reads until EOF. Aim at 97.5% of total by
        # MemAvailable: the estimate counts some cache as reclaimable that is
        # not, so the use reached lands about 5 points lower (95% landed at
        # 89.6%, just short of the threshold), and still below 100%, so the
        # kernel's own OOM killer stays out of it.
        machine.succeed(
            "total=$(awk '/MemTotal/ {print $2}' /proc/meminfo); "
            "avail=$(awk '/MemAvailable/ {print $2}' /proc/meminfo); "
            "kib=$(( avail - total / 40 )); "
            "systemd-run --uid=alice --unit=hog --setenv=PATH=/run/current-system/sw/bin sh -c "
            "\"{ head -c $(( kib * 1024 )) /dev/zero; sleep 600; } | tail >/dev/null\""
        )
        try:
            machine.wait_until_succeeds("journalctl -u oomkiller | grep -q 'Killed process name=tail'", timeout=60)
        except Exception:
            print(machine.execute("free -m; ps -o pid,rss,stat,comm,args -u alice; systemctl status hog oomkiller --no-pager -n 8")[1])
            raise
        # The log names the command (#2).
        machine.succeed("journalctl -u oomkiller | grep 'Killed process name=tail' | grep -q 'cmdline=tail'")
        machine.wait_until_fails("pgrep -u alice -x tail", timeout=30)
        machine.succeed("journalctl -u oomkiller | grep -q 'Memory threshold exceeded (90%)'")
        # The daemon itself survives, still small after a walk of the process table (#1).
        machine.succeed("systemctl is-active oomkiller.service")
        machine.succeed("test \"$(ps -o nlwp= -C oomkiller)\" -le 4")
        machine.succeed("test \"$(ps -o rss= -C oomkiller)\" -lt 30000")

    with subtest("help, version and status return at once and start no second watcher (#17)"):
        exe = machine.succeed("readlink -f /proc/$(pgrep -x oomkiller)/exe").strip()
        machine.succeed(f"su alice -s /bin/sh -c '{exe} --help' | grep -q 'usage: oomkiller'")
        machine.succeed(f"su alice -s /bin/sh -c '{exe} --version' | grep -q '^oomkiller '")
        machine.succeed(f"su alice -s /bin/sh -c '{exe} status' | grep -q '^threshold=90% used='")
        # The driver runs commands under errexit: catch the status, then test it.
        machine.succeed(f"rc=0; su alice -s /bin/sh -c '{exe} --bogus' 2>/dev/null || rc=$?; test $rc -eq 2")
        machine.succeed("test \"$(pgrep -c -x oomkiller)\" -eq 1")
  '';
}
