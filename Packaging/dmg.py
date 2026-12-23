# Layout of the window that opens with the disk image. Read by dmgbuild.
import os

app = defines["app"]  # noqa: F821 (dmgbuild provides it)
app_name = os.path.basename(app)

format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents/Resources/AppIcon.icns")

window_rect = ((320, 300), (560, 340))
default_view = "icon-view"
icon_size = 128
text_size = 13
icon_locations = {app_name: (150, 150), "Applications": (410, 150)}

show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
