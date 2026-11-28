{
  description = "garnixlogs — garnix CI build logs as plain text on the tailnet";

  # Pins live in .tack/pins.toml (`recomposable = true`); these placeholders
  # only let plain flakes `follows` them (manic-systems/tack#260).
  inputs = {
    empty = {
      url = "file+https://raw.githubusercontent.com/NixOS/nixpkgs/619c39f6eac5d1ed6b8f073a9414baf7034b2356/nixos/tests/empty-file";
      flake = false;
    };
    nixpkgs.follows = "empty";
    go.follows = "empty";
    flake-utils.follows = "empty";
  };

  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) {
        overrides = args.tackOverrides or { };
        flakeInputs = args;
      };
      inherit (inputs) nixpkgs flake-utils kranix;
      kn = kranix.lib;
      callApp = pkgs: kn.callGoApp pkgs inputs.go ./package.nix { };
      common = pkgs: {
        inherit pkgs;
        root = ./.;
        pname = "garnixlogs";
        inherit (callApp pkgs) vendorHash;
        goSource = inputs.go;
        package = callApp pkgs;
      };
    in
    {
      overlays.default = final: _: { garnixlogs = callApp final; };
      nixosModules.default = import ./module.nix callApp;
    }
    # eachDefaultSystem still lists x86_64-darwin, which nixpkgs 26.11 dropped:
    # evaluating any output for it throws.
    // flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        common' = common pkgs;
        tools = kn.goDevTools common';
      in
      {
        packages.default = common'.package;
        formatter = kn.formatter common';
        devShells.default = pkgs.mkShell {
          packages = [
            tools.go
            tools.gopls
            tools.golangci-lint
            tools.gofumpt
            (kn.formatter common')
            pkgs.prek
            tools.govulncheck
          ];
          shellHook = ''
            # Never fetch a toolchain: a go.mod ahead of the pinned Go must be a
            # loud error, not a silent download from go.dev outside the store.
            export GOTOOLCHAIN=local
          '';
        };
        checks = {
          build = common'.package;
          gotest = kn.goTest (common' // { goRace = true; });
          golangci-lint = kn.goLint common';
          formatting = kn.goFormat common';
        }
        # NixOS module evaluation needs a Linux system.
        // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          module-eval = import ./module-eval.nix {
            inherit
              pkgs
              self
              nixpkgs
              system
              ;
          };
        };
      }
    );
}
