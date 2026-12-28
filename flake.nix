{
  description = "A development shell for building Moonlight V+ on NixOS";

  # The same nixpkgs as CtrlAssist's lock, so the two build on one toolchain.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
        };
      };
      # What app/build.gradle asks for: compileSdk 36.1 and its NDK.
      buildTools = "36.1.0";
      cmake = "3.22.1";
      ndk = "28.2.13676358";
      android = pkgs.androidenv.composeAndroidPackages {
        platformVersions = [
          "36"
          "36.1"
        ];
        buildToolsVersions = [
          "36.0.0"
          buildTools
        ];
        includeCmake = true;
        cmakeVersions = [ cmake ];
        includeNDK = true;
        ndkVersions = [ ndk ];
        includeEmulator = false;
        includeSystemImages = false;
      };
      sdk = "${android.androidsdk}/libexec/android-sdk";
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.jdk21
          android.androidsdk
          pkgs.android-tools
        ];
        ANDROID_HOME = sdk;
        ANDROID_SDK_ROOT = sdk;
        ANDROID_NDK_ROOT = "${sdk}/ndk/${ndk}";
        # The audio-haptics SDK, a Gradle project built in place, is cloned where
        # CI keeps it, at the commit CI names.
        shellHook = ''
          export AUDIO_HAPTICS_SDK_DIR="$PWD/.deps/moonlight-audio-haptics"
          ref=$(sed -n "s/^ *AUDIO_HAPTICS_SDK_REF: *\\([0-9a-f]*\\).*/\\1/p" .github/workflows/android-ci.yml)
          if [ ! -d "$AUDIO_HAPTICS_SDK_DIR/.git" ]; then
            git clone --quiet https://github.com/AlkaidLab/moonlight-audio-haptics.git "$AUDIO_HAPTICS_SDK_DIR"
          fi
          if [ "$(git -C "$AUDIO_HAPTICS_SDK_DIR" rev-parse HEAD)" != "$ref" ]; then
            git -C "$AUDIO_HAPTICS_SDK_DIR" fetch --quiet origin "$ref"
            git -C "$AUDIO_HAPTICS_SDK_DIR" checkout --quiet --detach "$ref"
          fi
        '';
        # The Android Gradle plugin fetches its own aapt2 from Maven, a binary
        # built for other distributions; the SDK's is built for this one.
        GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdk}/build-tools/${buildTools}/aapt2";
      };
    };
}
