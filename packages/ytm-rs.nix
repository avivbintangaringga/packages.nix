{
  alsa-lib,
  base,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gsettings-desktop-schemas,
  gtk3,
  libGL,
  libsoup_3,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  openssl,
  vulkan-loader,
  wayland,
  webkitgtk_4_1,
  wrapGAppsHook3,
}:

base.overrideAttrs (old: {
  buildInputs = old.buildInputs ++ [
    webkitgtk_4_1
    gtk3
    cairo
    gdk-pixbuf
    libsoup_3
    glib
    openssl
    dbus
    alsa-lib
    glib-networking
    gsettings-desktop-schemas
  ];
  nativeBuildInputs = old.nativeBuildInputs ++ [ wrapGAppsHook3 ];
  runtimeDependencies = [
    libGL
    vulkan-loader
    libxkbcommon
    wayland
    libx11
    libxcursor
    libxi
    libxrandr
    libxcb
  ];
})
