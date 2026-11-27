{
  description = "Prebuilt GitHub release binaries";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, self }:
    let
      lib = nixpkgs.lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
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

          isDeb = lib.hasSuffix ".deb" assetName;
          isZip = lib.hasSuffix ".zip" assetName;
          isArchive = lib.any (e: lib.hasSuffix e assetName) [
            ".tar.gz"
            ".tgz"
            ".tar.xz"
            ".tar.bz2"
            ".tar.zst"
            ".zip"
          ];
          bins = p.bins or [ name ];

          src = pkgs.fetchurl {
            inherit (asset) hash;
            url = "https://github.com/${p.owner}/${p.repo}/releases/download/${tag}/${assetName}";
          };

          base = pkgs.stdenv.mkDerivation (
            {
              inherit (p) version;
              inherit src;
              buildInputs = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.stdenv.cc.cc.lib ];
              dontBuild = true;
              dontConfigure = true;
              dontUnpack = !(isArchive || isDeb);
              installPhase =
                if isDeb then
                  ''
                    runHook preInstall
                    mkdir -p $out

                    # Standard FHS payload
                    if [ -d usr ]; then cp -r usr/. $out/; fi
                    # Many vendor debs install under /opt
                    if [ -d opt ]; then cp -r opt $out/opt; fi

                    # Make sure every requested binary ends up in $out/bin
                    ${lib.concatMapStringsSep "\n" (bin: ''
                      if [ ! -e "$out/bin/${bin}" ]; then
                        f=$(find $out -type f -name ${lib.escapeShellArg bin} -perm -u+x | head -n1)
                        [ -n "$f" ] || { echo "binary ${bin} not found in deb"; exit 1; }
                        mkdir -p $out/bin
                        ln -s "$f" "$out/bin/${bin}"
                      fi
                    '') bins}
                    runHook postInstall
                  ''
                else
                  ''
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
                lib.optionals isZip [ pkgs.unzip ]
                ++ lib.optionals isDeb [ pkgs.dpkg ]
                ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.autoPatchelfHook ];
              pname = name;
              sourceRoot = ".";
            }
            // lib.optionalAttrs isDeb {
              # stdenv can't unpack .deb by default
              unpackCmd = "dpkg-deb -x $curSrc .";
            }
          );

          custom = ./packages/${name}.nix;
        in
        if
          builtins.pathExists custom
        # newScope: custom files may request any of base / src / version plus anything from nixpkgs
        then
          (pkgs.newScope {
            inherit base src;
            inherit (p) version;
          })
            custom
            { }
        else
          base;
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
