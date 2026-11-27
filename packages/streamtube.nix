{
  base,
  ffmpeg,
  lib,
  libGL,
  libxcb,
  libxkbcommon,
  makeWrapper,
  mpv-unwrapped,
  vulkan-loader,
  wayland,
  yt-dlp,
}:

base.overrideAttrs (old: {
  buildInputs = old.buildInputs ++ [
    libxcb
    libxkbcommon
  ];
  nativeBuildInputs = old.nativeBuildInputs ++ [ makeWrapper ];
  postFixup = ''
    wrapProgram $out/bin/streamtube \
      --prefix PATH : ${
        lib.makeBinPath [
          yt-dlp
          ffmpeg
        ]
      }
  '';
  runtimeDependencies = [
    mpv-unwrapped
    vulkan-loader
    libGL
    wayland
  ];
})
