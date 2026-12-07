{
  description = "Ravex differential AV1 decoder performance laboratory";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/b6018f87da91d19d0ab4cf979885689b469cdd41";
    c-src = {
      url = "github:videolan/dav1d/1a368347e480004ee4b1edd38e4ac1cef509b5b9";
      flake = false;
    };
    rust-src = {
      url = "github:memorysafety/rav1d/2e7216c20ac2a75de204d6c8d7268b75a45959b4";
      flake = false;
    };
  };
  outputs = { self, nixpkgs, c-src, rust-src }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      cDecoder = pkgs.stdenv.mkDerivation {
        pname = "ravex-dav1d";
        version = "1a368347";
        src = c-src;
        nativeBuildInputs = with pkgs; [ meson ninja pkg-config nasm ];
        mesonBuildType = "release";
        mesonFlags = [
          "-Ddefault_library=static"
          "-Denable_tests=false"
          "-Dxxhash_muxer=disabled"
        ];
      };
      cTraceDecoder = cDecoder.overrideAttrs (old: {
        pname = "ravex-dav1d-i002";
        patches = (old.patches or []) ++ [ ./patches/I002-c-worker-counters.patch ];
      });
      rustDecoder = pkgs.rustPlatform.buildRustPackage {
        pname = "ravex-rav1d";
        version = "2e7216c2";
        src = rust-src;
        cargoLock.lockFile = "${rust-src}/Cargo.lock";
        nativeBuildInputs = with pkgs; [ nasm pkg-config ];
        cargoBuildFlags = [ "-p" "rav1d-cli" "--bin" "dav1d" ];
        doCheck = false; # Differential smoke test below; full upstream vectors in C01.
        installPhase = ''
          runHook preInstall
          mkdir -p "$out/bin"
          binary=$(find target -type f -path '*/release/dav1d' -print -quit)
          test -n "$binary"
          install -m755 "$binary" "$out/bin/dav1d"
          runHook postInstall
        '';
      };
      candidateDecoder = rustDecoder.overrideAttrs (old: {
        pname = "ravex-rav1d-e001";
        patches = (old.patches or []) ++ [ ./patches/E001-pending-merge-fast-path.patch ];
      });
      e002Decoder = rustDecoder.overrideAttrs (old: {
        pname = "ravex-rav1d-e002";
        patches = (old.patches or []) ++ [ ./patches/E002-init-candidate-mask.patch ];
      });
      traceDecoder = rustDecoder.overrideAttrs (old: {
        pname = "ravex-rav1d-i001";
        patches = (old.patches or []) ++ [ ./patches/I001-worker-counters.patch ];
      });
      timer = pkgs.runCommand "ravex-monotonic-timer" {
        nativeBuildInputs = [ pkgs.rustc pkgs.stdenv.cc ];
      } ''
        mkdir -p "$out/bin"
        rustc --edition=2021 -O ${./scripts/timer.rs} -o "$out/bin/ravex-timer"
      '';
      runner = pkgs.writeShellApplication {
        name = "ravex";
        runtimeInputs = with pkgs; [ bash coreutils findutils gawk gnugrep gnused diffutils ffmpeg time gnutar gzip util-linux jq ];
        text = ''
          export RAVEX_C="${cDecoder}/bin/dav1d"
          export RAVEX_RUST="${rustDecoder}/bin/dav1d"
          export RAVEX_REV="${self.rev or "uncommitted"}"
          export RAVEX_NIXPKGS="b6018f87da91d19d0ab4cf979885689b469cdd41"
          export RAVEX_RUSTC="${pkgs.rustc}/bin/rustc"
          export RAVEX_CC="${pkgs.stdenv.cc}/bin/cc"
          export RAVEX_FFMPEG="${pkgs.ffmpeg}/bin/ffmpeg"
          export RAVEX_TIMER="${timer}/bin/ravex-timer"
          export RAVEX_TIME="${pkgs.time}/bin/time"
          exec bash ${./scripts/run.sh} "$@"
        '';
      };
      candidateRunner = pkgs.writeShellApplication {
        name = "ravex-candidate";
        text = ''
          export RAVEX_CANDIDATE="${candidateDecoder}/bin/dav1d"
          exec ${runner}/bin/ravex "$@"
        '';
      };
      e002Runner = pkgs.writeShellApplication {
        name = "ravex-e002";
        text = ''
          export RAVEX_CANDIDATE="${e002Decoder}/bin/dav1d"
          export RAVEX_EXPERIMENT=E002
          exec ${runner}/bin/ravex "$@"
        '';
      };
      cTraceRunner = pkgs.writeShellApplication {
        name = "ravex-ctrace";
        text = ''
          export RAVEX_CTRACE="${cTraceDecoder}/bin/dav1d"
          exec ${runner}/bin/ravex "$@"
        '';
      };
      traceRunner = pkgs.writeShellApplication {
        name = "ravex-trace";
        text = ''
          export RAVEX_TRACE="${traceDecoder}/bin/dav1d"
          exec ${runner}/bin/ravex "$@"
        '';
      };
      # Local experiment lane: no compiled Rust dependency derivation.
      cacheTools = with pkgs; [ bash coreutils findutils gawk gnugrep gnused diffutils
        ffmpeg time gnutar gzip util-linux jq cargo rustc stdenv.cc
        stdenv.cc.bintools nasm pkg-config patch ];
      cachedRunner = pkgs.writeShellApplication {
        name = "ravex-cached";
        runtimeInputs = cacheTools ++ [ pkgs.mold ];
        text = ''
          export RAVEX_C="${cDecoder}/bin/dav1d"
          export RAVEX_REV="${self.rev or "uncommitted"}"
          export RAVEX_NIXPKGS="b6018f87da91d19d0ab4cf979885689b469cdd41"
          export RAVEX_RUSTC="${pkgs.rustc}/bin/rustc"
          export RAVEX_CC="${pkgs.stdenv.cc}/bin/cc"
          export RAVEX_FFMPEG="${pkgs.ffmpeg}/bin/ffmpeg"
          export RAVEX_TIMER="${timer}/bin/ravex-timer"
          export RAVEX_TIME="${pkgs.time}/bin/time"
          export RAVEX_CARGO="${pkgs.cargo}/bin/cargo"
          export RAVEX_AR="${pkgs.stdenv.cc.bintools}/bin/ar"
          export RAVEX_BUILD_PATH="${pkgs.lib.makeBinPath cacheTools}"
          export RAVEX_LINKER_PATH="${pkgs.mold}/bin"
          export RAVEX_CACHE_RECIPE="${builtins.hashFile "sha256" ./scripts/cache-recipe-v1.txt}"
          export RAVEX_SOURCE="${rust-src}"
          export RAVEX_VENDOR="${rustDecoder.cargoDeps}"
          export RAVEX_E001="${./patches/E001-pending-merge-fast-path.patch}"
          export RAVEX_E002="${./patches/E002-init-candidate-mask.patch}"
          export RAVEX_E003="${./patches/E003-empty-queue-notify.patch}"
          export RAVEX_I001="${./patches/I001-worker-counters.patch}"
          export RAVEX_I003="${./patches/I003-readiness-probe.patch}"
          export RAVEX_RUN_SCRIPT="${./scripts/run.sh}"
          exec bash ${./scripts/cached-build.sh} "$@"
        '';
      };
    in {
      packages.${system} = { default = runner; cached = cachedRunner; dav1d = cDecoder; rav1d = rustDecoder; candidate = candidateRunner; rav1d-e001 = candidateDecoder; e002 = e002Runner; rav1d-e002 = e002Decoder; ctrace = cTraceRunner; dav1d-i002 = cTraceDecoder; trace = traceRunner; rav1d-i001 = traceDecoder; };
      apps.${system} = {
        default = { type = "app"; program = "${runner}/bin/ravex"; };
        cached = { type = "app"; program = "${cachedRunner}/bin/ravex-cached"; };
        candidate = { type = "app"; program = "${candidateRunner}/bin/ravex-candidate"; };
        e002 = { type = "app"; program = "${e002Runner}/bin/ravex-e002"; };
        ctrace = { type = "app"; program = "${cTraceRunner}/bin/ravex-ctrace"; };
        trace = { type = "app"; program = "${traceRunner}/bin/ravex-trace"; };
      };
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [ bash rustc cargo clang llvm meson ninja nasm pkg-config shellcheck ffmpeg jq hyperfine ];
      };
    };
}
