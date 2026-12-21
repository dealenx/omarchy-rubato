"""Sample the shell process (not its helpers) across explicit QML boundaries."""
import os
from pathlib import Path
import subprocess
import sys
import time

def sample(pid):
    proc = Path("/proc") / str(pid)
    fields = (proc / "stat").read_text().rsplit(")", 1)[1].split()
    ticks = int(fields[11]) + int(fields[12])
    mem = {line.split()[0]: int(line.split()[1]) for line in
           (proc / "smaps_rollup").read_text().splitlines() if line.startswith(("Rss:", "Pss:"))}
    return time.monotonic(), ticks, mem["Rss:"], mem["Pss:"]

with subprocess.Popen(sys.argv[1:], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) as child:
    prev = None
    for line in child.stdout:
        print(line, end="", flush=True)
        if "PROFILE " not in line:
            continue
        name = line.split("PROFILE ")[1].strip()
        now = sample(child.pid)
        if prev:
            elapsed = now[0]-prev[0]
            ticks = now[1]-prev[1]
            cpu = 100*ticks/os.sysconf("SC_CLK_TCK")/elapsed
            print(f"METRIC {phase} {elapsed:.2f}s {ticks}ticks {cpu:.3f}% RSS={now[2]} PSS={now[3]} deltaPSS={now[3]-prev[3]}", flush=True)
        phase, prev = name, now
    sys.exit(child.wait())
