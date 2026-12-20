"""Run Quickshell against two deterministic players on smoke.sh's private bus."""
import os
import subprocess
import sys

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

assert os.environ["XDG_RUNTIME_DIR"] in os.environ["DBUS_SESSION_BUS_ADDRESS"]
DBusGMainLoop(set_as_default=True)
ROOT = "org.mpris.MediaPlayer2"
PLAYER = ROOT + ".Player"
PROPS = "org.freedesktop.DBus.Properties"
calls = []


class Player(dbus.service.Object):
    def __init__(self, app):
        self.app = app
        self.playing = app == "sampleA"
        self.bus = dbus.SessionBus(private=True)
        self.busname = dbus.service.BusName(ROOT + "." + app, bus=self.bus)
        super().__init__(self.busname, "/org/mpris/MediaPlayer2")

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        if interface == ROOT:
            return dict(Identity=self.app, DesktopEntry=self.app, CanRaise=False, CanQuit=False,
                        HasTrackList=False, SupportedUriSchemes=dbus.Array([],signature="s"),
                        SupportedMimeTypes=dbus.Array([],signature="s"))
        meta = dbus.Dictionary({"mpris:trackid": dbus.ObjectPath("/mock/track1"),
                                "mpris:length": dbus.Int64(120000000),
                                "xesam:title": "Fictional title"}, signature="sv")
        return dict(PlaybackStatus="Playing" if self.playing else "Paused", Metadata=meta,
                    Rate=1.0, MinimumRate=1.0, MaximumRate=1.0, Volume=1.0, Shuffle=False,
                    LoopStatus="None", Position=dbus.Int64(0), CanControl=True,
                    CanPlay=True, CanPause=True, CanSeek=True, CanGoNext=True, CanGoPrevious=True)

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, interface, key):
        return self.GetAll(interface)[key]

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated):
        pass

    def change(self, command, playing):
        self.playing = playing
        calls.append((self.app, command))
        self.PropertiesChanged(PLAYER, {"PlaybackStatus":"Playing" if self.playing else "Paused"}, [])

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.change("toggle", not self.playing)

    @dbus.service.method(PLAYER)
    def Play(self):
        self.change("play", True)

    @dbus.service.method(PLAYER)
    def Pause(self):
        self.change("pause", False)
        if self.app == "sampleA" and calls.count(("sampleA", "pause")) == 2:
            remote = os.environ["PIPEWIRE_REMOTE"]
            assert remote == os.environ["XDG_RUNTIME_DIR"] + "/pipewire-0"
            subprocess.run(["pw-metadata", "-n", "default", "0", "default.audio.sink",
                            '{"name":"TestSpeakers"}', "Spa:String:JSON"], check=True)

    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, track, position):
        calls.append((self.app, str(track), int(position)))

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, position):
        calls.append((self.app, "/mock/track1", int(position)))


players = [Player("sampleA"), Player("sampleB")]
loop = GLib.MainLoop()
child = subprocess.Popen(sys.argv[1:])
def finished():
    if child.poll() is None:
        return True
    loop.quit()
    return False
GLib.timeout_add(20, finished)
loop.run()
assert child.returncode == 0
if os.environ["RUBATO_BUS_TEST"] == "focus":
    assert calls == [("sampleB", "play"), ("sampleA", "pause"), ("sampleB", "pause"),
                     ("sampleA", "play"), ("sampleB", "play"), ("sampleA", "pause"),
                     ("sampleB", "pause")], calls
else:
    # Quickshell resolves togglePlaying on a paused source to an explicit Play.
    assert calls == [("sampleB", "play"), ("sampleB", "/mock/track1", 30000000)], calls
