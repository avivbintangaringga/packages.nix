{
  description = "Prebuilt GitHub release binaries";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, self }:
    let
      lib = nixpkgs.lib;
      systems = [
        "x86_64-linux"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      sources = builtins.fromJSON (builtins.readFile ./sources.json);

      mkPackage =
        pkgs: name: p:
        let
          system = pkgs.stdenv.hostPlatform.system;
          asset = p.assets.${system};
          tag = "${p.tagPrefix or ""}${p.version}";
          assetName = lib.replaceStrings [ "{version}" "{tag}" ] [ p.version tag ] asset.name;
          isArchive = lib.any (e: lib.hasSuffix e assetName) [
            ".tar.gz"
            ".tgz"
            ".tar.xz"
            ".tar.bz2"
            ".tar.zst"
            ".zip"
          ];
          bins = p.bins or [ name ];
        in
        pkgs.stdenv.mkDerivation {
          inherit (p) version;
          buildInputs = lib.optionals pkgs.stdenv.isLinux [ pkgs.stdenv.cc.cc.lib ];
          dontBuild = true;
          dontConfigure = true;
          dontUnpack = !isArchive;
          installPhase = ''
            runHook preInstall
            ${lib.concatMapStringsSep "\n" (
              bin:
              if isArchive then
                ''
                  f=$(find . -type f -name ${lib.escapeShellArg bin} | head -n1)
                  [ -n "$f" ] || { echo "binary ${bin} not found in archive"; exit 1; }
                  install -Dm755 "$f" "$out/bin/${bin}"
                ''
              else
                ''
                  install -Dm755 "$src" "$out/bin/${bin}"
                ''
            ) bins}
            runHook postInstall
          '';
          meta = {
            homepage = "https://github.com/${p.owner}/${p.repo}";
            mainProgram = lib.head bins;
            platforms = builtins.attrNames p.assets;
          };
          nativeBuildInputs =
            lib.optionals (isArchive && lib.hasSuffix ".zip" assetName) [ pkgs.unzip ]
            ++ lib.optionals pkgs.stdenv.isLinux [ pkgs.autoPatchelfHook ];
          pname = name;
          sourceRoot = ".";
          src = pkgs.fetchurl {
            inherit (asset) hash;
            url = "https://github.com/${p.owner}/${p.repo}/releases/download/${tag}/${assetName}";
          };
        };
    in
    {
      overlays.default = final: _prev: self.packages.${final.stdenv.hostPlatform.system} or { };
      packages = forAllSystems (
        pkgs:
        let
          system = pkgs.stdenv.hostPlatform.system;
        in
        lib.mapAttrs (mkPackage pkgs) (lib.filterAttrs (_: p: p.assets ? ${system}) sources)
      );
    };
}
