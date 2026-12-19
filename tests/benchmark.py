"""Short isolated steady-state probe. Run via smoke.sh --benchmark [seconds]."""
import os
from pathlib import Path
import subprocess
import sys
import time


def sample(pid):
    proc = Path("/proc") / str(pid)
    fields = (proc / "stat").read_text().rsplit(")", 1)[1].split()
    ticks = int(fields[11]) + int(fields[12])
    pss = next(int(line.split()[1]) for line in (proc / "smaps_rollup").read_text().splitlines()
               if line.startswith("Pss:"))
    return ticks, pss


def measure(mode, duration):
    env = dict(os.environ, RUBATO_BENCH=mode)
    with subprocess.Popen(sys.argv[2:], env=env) as child:
        try:
            time.sleep(1.5)
            before, _ = sample(child.pid)
            start = time.monotonic()
            time.sleep(duration)
            after, pss = sample(child.pid)
            elapsed = time.monotonic() - start
            cpu = (after - before) * 100 / os.sysconf("SC_CLK_TCK") / elapsed
            print(f"{mode} duration={elapsed:.2f}s cpu={cpu:.3f}% pss={pss}KiB", flush=True)
            return pss
        finally:
            child.terminate()
            child.wait(timeout=3)


duration = int(sys.argv[1])
baseline = measure("baseline", duration)
enabled = measure("empty", duration)
print(f"Incremental empty PSS {(enabled - baseline) / 1024:.2f} MiB")
print("RUBATO_PASS")
