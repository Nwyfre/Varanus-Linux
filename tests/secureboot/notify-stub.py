#!/usr/bin/python3
# SPDX-License-Identifier: MIT
# Minimal freedesktop notification server for headless tests: owns
# org.freedesktop.Notifications on the session bus and appends each Notify call to
# the file in argv[1] as "app|summary|body|urgency=N". Runs in the test VM (needs
# python3-gobject and the Gio typelib), not on the host.
import sys

from gi.repository import Gio, GLib

XML = """<node><interface name="org.freedesktop.Notifications">
<method name="Notify"><arg type="s" direction="in"/><arg type="u" direction="in"/>
<arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/>
<arg type="as" direction="in"/><arg type="a{sv}" direction="in"/><arg type="i" direction="in"/>
<arg type="u" direction="out"/></method>
<method name="GetCapabilities"><arg type="as" direction="out"/></method>
<method name="GetServerInformation"><arg type="s" direction="out"/><arg type="s" direction="out"/>
<arg type="s" direction="out"/><arg type="s" direction="out"/></method>
<method name="CloseNotification"><arg type="u" direction="in"/></method>
</interface></node>"""

log = open(sys.argv[1], "a", buffering=1)
iface = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]


def on_call(_conn, _sender, _path, _iface, method, params, inv):
    if method == "Notify":
        app, _id, _icon, summary, body, _actions, hints, _timeout = params.unpack()
        log.write(f"{app}|{summary}|{body}|urgency={hints.get('urgency')}\n")
        inv.return_value(GLib.Variant("(u)", (1,)))
    elif method == "GetCapabilities":
        inv.return_value(GLib.Variant("(as)", (["body"],)))
    elif method == "GetServerInformation":
        inv.return_value(GLib.Variant("(ssss)", ("notify-stub", "Varanus", "1", "1.2")))
    else:
        inv.return_value(None)


def on_bus(conn, _name):
    conn.register_object("/org/freedesktop/Notifications", iface, on_call, None, None)


Gio.bus_own_name(Gio.BusType.SESSION, "org.freedesktop.Notifications",
                 Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
GLib.MainLoop().run()
