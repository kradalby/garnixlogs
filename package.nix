# callPackage-style, so `.override { buildGoModule = …; }` swaps the Go.
{ lib, buildGoModule }:
buildGoModule {
  pname = "garnixlogs";
  version = "0-unstable-2026-12-01";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./go.mod
      ./go.sum
      (lib.fileset.fileFilter (f: f.hasExt "go") ./.)
    ];
  };
  vendorHash = (lib.importJSON ./flakehashes.json).vendor.sri;
  subPackages = [ "cmd/garnixlogs" ];
  meta.mainProgram = "garnixlogs";
}
