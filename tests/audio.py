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


def create(name, direction):
    subprocess.run(["pw-cli", "create-node", "adapter",
                    "{ factory.name=support.null-audio-sink object.linger=true "
                    "audio.position=[ FL FR ] application.name=Duplicate "
                    f"node.name=RubatoTest{name} media.class=Stream/{direction}/Audio }}"], check=True)


for label, kind in [("A", "Output"), ("B", "Output"), ("C", "Input")]:
    create(label, kind)
before = snapshot()
assert len(before) == 3
# Exercise physical node removal on this private graph. Leave the original
# duplicate and capture sentinels in place for the final comparison.
with subprocess.Popen(sys.argv[1:], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) as child:
    for line in child.stdout:
        print(line, end="", flush=True)
        if "ADD_SENTINEL" in line:
            create("D", "Output")
        if "REPLACE_SENTINEL" in line:
            nodes = json.loads(subprocess.check_output(["pw-dump"]))
            node = next(n for n in nodes if n["type"] == "PipeWire:Interface:Node"
                        and n["info"]["props"].get("node.name") == "RubatoTestD")
            subprocess.run(["pw-cli", "destroy", str(node["id"])], check=True)
            create("D", "Output")
    assert child.wait() == 0

after = snapshot()
for name in ["RubatoTestB", "RubatoTestC"]:
    assert before[name] == after[name], name
assert after["RubatoTestD"] == before["RubatoTestB"]
a = after["RubatoTestA"]
assert a["mute"] and all(0 < v < 0.5 for v in a["channelVolumes"]) and len(a["channelVolumes"]) == 2, a
print("RUBATO_PASS isolated PipeWire volume and mute")
