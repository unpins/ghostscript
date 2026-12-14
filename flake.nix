{
  description = "Ghostscript as a single self-contained binary";

  nixConfig = {
    extra-substituters = [ "https://unpins.cachix.org" ];
    extra-trusted-public-keys = [ "unpins.cachix.org-1:DDaShjbZ8VvcqxeTcAU3kV9vxZQBlyb7V/uLBHfTynI=" ];
  };

  inputs.unpins-lib.url = "github:unpins/nix-lib";

  # Runtime data needs no VFS: upstream's COMPILE_INITS (on by default) builds
  # Resource/ (Init, CMaps, the 35 URW fonts), lib/ and the ICC profiles into
  # the binary's %rom% filesystem.
  #
  # The ~25 shell scripts upstream installs next to gs (ps2pdf, pdf2ps,
  # eps2eps, gslp, ...) only rewrite the command line and exec gs. A patch
  # makes gs build the same command line itself when run under one of those
  # names, so they ship as aliases of the one binary.
  outputs = { self, unpins-lib }:
    let
      lib = unpins-lib.lib;

      aliases = [
        "eps2eps" "gsdj" "gsdj500" "gslj" "gslp" "gsnd"
        "pdf2ps" "pf2afm" "pfbtopfa" "printafm" "ps2ascii" "ps2epsi"
        "ps2pdf" "ps2pdf12" "ps2pdf13" "ps2pdf14" "ps2pdfwr" "ps2ps"
        # upstream ships no page for these three
        { name = "pdf2dsc"; noMan = true; }
        { name = "pphs"; noMan = true; }
        { name = "ps2ps2"; noMan = true; }
      ];

      tuneGs = p: drv: drv.overrideAttrs (o:
        let
          # nixpkgs copies extra fonts (Charter, Utopia, Hershey, the
          # Cyrillic and kana sets Fontmap.GS names) into $fonts after the
          # build. Put them in Resource/Font before it instead, which the
          # %rom% takes whole.
          fontsDir = builtins.appendContext
            (builtins.head (builtins.match ".*cp -rv ([^ ]+)/\\* .*" o.postInstall))
            (builtins.getContext o.postInstall);
        in
        {
          patches = o.patches ++ [ ./patches/scripts-in-gs.patch ];
          # In %rom%, through $fonts and not buildInputs.
          passthru = (o.passthru or { }) // {
            unpinComponents = [ {
              pname = "ghostscript-fonts-std";
              version = "8.11";
              license = "GPL-2.0-only";
              src = p.buildPackages.fetchurl {
                url = "mirror://sourceforge/gs-fonts/ghostscript-fonts-std-8.11.tar.gz";
                hash = "sha256-DrbzVhGfLkmyVjIQhS4X9X+dzFdV81Cmmkag1kGgxAE=";
              };
            } {
              # The tarball has no license file, and the headers of Charter and
              # Utopia predate their grants: ghostscript's Fontmap.GS has the terms.
              pname = "ghostscript-fonts-other";
              version = "6.0";
              license = [
                "Bitstream-Charter" "Adobe-Utopia" "GPL-2.0-or-later" "OFL-1.1"
                "LicenseRef-PublicDomain"
                # Thomas Wolff's Hershey fonts: "freeware", not to be sold.
                "LicenseRef-Hershey-Wolff"
              ];
              src = p.buildPackages.fetchurl {
                url = "mirror://gnu/ghostscript/gnu-gs-fonts-other-6.0.tar.gz";
                hash = "sha256-gUbMzEaZ/p2rhBRGvdFwOfR2nJA+zrVECRiLkgdUqrM=";
              };
              texts = [ (p.buildPackages.runCommand "Fontmap.GS-notices" { } ''
                tar xOf ${o.src} --wildcards '*/Resource/Init/Fontmap.GS' \
                  | sed -n '/X11R5 distribution/,/^\/Arial/p' | grep -v '^/Arial' > $out
                for t in 'under all Bitstream' 'Adobe Copyright notice' 'contributed by URW' \
                  'Open Font License' 'Public-domain fonts' 'not to be sold'; do grep -q "$t" $out; done
              '') ];
            } ];
          };
          # nixpkgs builds the shared library (`so`); build and install gs.
          buildFlags = [ ];
          installTargets = [ "install" ];
          # nixpkgs' check renders upstream's examples; gsx is the shared build's.
          doInstallCheck = drv.stdenv.buildPlatform.canExecute drv.stdenv.hostPlatform;
          installCheckPhase = builtins.replaceStrings [ "$out/bin/gsx --version\n" ] [ "" ] o.installCheckPhase;
          preBuild = (o.preBuild or "") + ''
            find ${fontsDir}/ -maxdepth 1 -type f -exec cp {} Resource/Font/ \;
            # COMPILE_INITS puts Resource/ in %rom% but still installs lib/
            # (gslp.ps, ps2epsi.ps, printafm.ps, ... the converters run) on
            # disk. Put exactly what install-libdata installs in %rom%lib/.
            make install-libdata DESTDIR=$TMPDIR/libdata >/dev/null
            libdir=$(find $TMPDIR/libdata -type d -name lib -path '*/ghostscript/*')
            libfiles=$(cd $libdir && ls | tr '\n' ' ')
            [ -f $libdir/gslp.ps ]
            makeFlagsArray+=("EXTRA_INIT_FILES=$libfiles")
          '' + p.lib.optionalString (p.stdenv.buildPlatform.config == p.stdenv.hostPlatform.config) ''
            # Not a cross build (darwin): the build-host tools (mkromfs) get the
            # target's -DHAVE_FONTCONFIG but not its include path.
            makeFlagsArray+=("XCFLAGSAUX=$($PKG_CONFIG --cflags fontconfig)")
          '';
          postInstall = ''
            mkdir -p $fonts
            # only gs is shipped; the two printer-spooler setup scripts are not
            # wrappers of gs; dvipdf runs TeX's dvips and gsbj's device isn't
            # built (README: Not included)
            find $out/bin -mindepth 1 ! -name gs ! -name gs.exe -delete
            find $man/share/man \( -name 'dvipdf.1*' -o -name 'gsbj.1*' \) -delete
          '';
          # bash is only there for the scripts' shebangs
          buildInputs = builtins.filter (d: !(p.lib.hasPrefix "bash" (d.pname or ""))) o.buildInputs;
        });
    in
    lib.mkStandaloneFlake {
      inherit self;
      name = "ghostscript";
      binName = "gs";
      smoke = [ "--version" ];
      smokePattern = "^10\\.";

      engine = "unpin-llvm";
      multicall = {
        # The `.exe` on the engine too, not the nixpkgs mingw-gcc cross.
        windows = true;
        programs = [{ name = "gs"; inherit aliases; }];
        # Dead data paths the static link bakes in: gs's own GS_LIB_DEFAULT
        # (its data is in %rom%), fontconfig's conf.avail, X11's locale and
        # error DBs, libcups' share/ and translations, and libpaper's store
        # papersize (nixpkgs writes `letter` there, libpaper's default
        # without it).
        removeReferences = [
          "ghostscript" "fontconfig-static" "libx11-static" "libxt-static"
          "cups-static" "libpaper-static"
        ];
      };

      build = pkgs:
        let
          p = pkgs.pkgsStatic;
          # nixpkgs' default: cups and X11 everywhere but darwin
          full = !p.stdenv.hostPlatform.isDarwin;
          # gs uses only the client library; PAM, Avahi and libusb serve the
          # cupsd scheduler and its backends, and PAM/Avahi don't build static.
          cups = (p.cups.override { pam = null; avahi = null; libusb1 = null; }).overrideAttrs (o: {
            configureFlags = map (f: if f == "--enable-pam" then "--disable-pam" else f) o.configureFlags;
          });
        in
        (tuneGs p (p.ghostscript.override {
          dynamicDrivers = false;
          cupsSupport = full;
          x11Support = full;
          inherit cups;
        })).overrideAttrs (o: p.lib.optionalAttrs p.stdenv.hostPlatform.isAarch32 {
          # brotli's 32-bit ARM fast-load macro declares after a statement
          postPatch = (o.postPatch or "") + ''
            sed -i 's/-Werror=declaration-after-statement//' configure configure.ac
          '';
        } // p.lib.optionalAttrs full {
          # nixpkgs lists cups here for cups-config, which CUPSCONFIG already
          # names; overriding cups bypasses splicing, so the target cups and
          # what it propagates (an xz the build host can't run) go on PATH.
          nativeBuildInputs = builtins.filter (d: d != cups) o.nativeBuildInputs;
          # AC_PATH_X links its probe with a bare -lX11, which a static libX11
          # (needs xcb/Xau/Xdmcp) fails.
          configureFlags = o.configureFlags ++ [
            "--x-includes=${p.libx11.dev}/include"
            "--x-libraries=${p.libx11.out}/lib"
          ];
          preConfigure = o.preConfigure + ''
            export LIBS="$($PKG_CONFIG --static --libs x11 xext xt ice sm) $LIBS"
          '';
        });

      windowsBuild = pkgs:
        let
          c = lib.mingwStaticCross pkgs;
          # gs links only libjbig2dec; the jbig2dec CLI's getopt_long trips mingw.
          jbig2dec = c.jbig2dec.overrideAttrs (o: {
            postPatch = (o.postPatch or "") + "sed -i 's/^bin_PROGRAMS = .*/bin_PROGRAMS =/' Makefile.am";
          });
        in
        (tuneGs c (c.ghostscript.override {
          dynamicDrivers = false;
          cupsSupport = false;
          x11Support = false;
          inherit jbig2dec;
        })).overrideAttrs (o: {
          patches = o.patches ++ [ ./patches/mingw-build.patch ./patches/mingw-cross.patch ];
          # the mingw openjpeg headers mark the API dllimport unless told the
          # library is static
          env = (o.env or { }) // {
            NIX_CFLAGS_COMPILE = (o.env.NIX_CFLAGS_COMPILE or "") + " -DOPJ_STATIC";
          };
        });
    };
}
