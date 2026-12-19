"""Create disconnected test nodes on the smoke runner's disposable graph."""
import json
import os
import subprocess
import sys

remote = os.environ["PIPEWIRE_REMOTE"]
if remote != os.environ["XDG_RUNTIME_DIR"] + "/pipewire-0" or not os.path.isfile(os.path.dirname(remote) + "/bus.conf"):
    sys.exit("Private runtime required")


def snapshot():
    nodes = json.loads(subprocess.check_output(["pw-dump"]))
    return {
        n["info"]["props"]["node.name"]: n["info"]["params"]["Props"][0]
        for n in nodes if n["type"] == "PipeWire:Interface:Node"
        and n["info"]["props"].get("node.name", "").startswith("RubatoTest")
    }


for name, direction in [("A", "Output"), ("B", "Output"), ("C", "Input")]:
    subprocess.run(["pw-cli", "create-node", "adapter",
                    "{ factory.name=support.null-audio-sink object.linger=true "
                    "audio.position=[ FL FR ] application.name=Duplicate "
                    f"node.name=RubatoTest{name} media.class=Stream/{direction}/Audio }}"], check=True)
before = snapshot()
assert len(before) == 3
subprocess.run(sys.argv[1:], check=True)
after = snapshot()
for name in ["RubatoTestB", "RubatoTestC"]:
    assert before[name] == after[name], name
a = after["RubatoTestA"]
assert a["mute"] and all(0 < v < 0.5 for v in a["channelVolumes"]) and len(a["channelVolumes"]) == 2, a
print("RUBATO_PASS isolated PipeWire volume and mute")
