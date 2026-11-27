{
  base,
  glib-networking,
  gtk3,
  lib,
  librsvg,
  nodejs_24,
  webkitgtk_4_1,
  wrapGAppsHook3,
}:

base.overrideAttrs (old: {
  buildInputs = old.buildInputs ++ [
    webkitgtk_4_1
    gtk3
    glib-networking
    librsvg
  ];
  dontStrip = true;
  nativeBuildInputs = old.nativeBuildInputs ++ [ wrapGAppsHook3 ];
  postInstall = ''
    find $out -name '*linux-arm64*.node' -delete
    rm $out/bin/libredb-studio-node
    ln -s ${lib.getExe nodejs_24} $out/bin/libredb-studio-node
  '';
})
