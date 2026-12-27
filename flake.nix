{
  description = "Keys Development Environment";

  inputs = { nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable"; };

  outputs = { self, nixpkgs }:
    let
      inherit (nixpkgs.lib) genAttrs;
      supportedSystems = [
        "aarch64-darwin"
        "x86_64-darwin"
        "x86_64-linux"
      ];
      forAllSystems = f: genAttrs supportedSystems (system: f system);
    in {
      packages = forAllSystems (system:
        let pkgs = import nixpkgs { inherit system; };
        in {
          default = pkgs.rustPlatform.buildRustPackage {
            pname = "keys";
            version = "0.0.0";
            src = ./cli;
            cargoLock.lockFile = ./cli/Cargo.lock;
            
            nativeBuildInputs = with pkgs; [
              pkg-config
            ];

            buildInputs = with pkgs; [
              openssl
              # The cargo setup hook sets AWS_LC_SYS_USE_SYSTEM=1, so rustls'
              # aws-lc-rs backend links against the system AWS-LC.
              aws-lc
            ];

            nativeCheckInputs = with pkgs; [
              # `gpg` must be on PATH for the PGP import integration test.
              gnupg
              # reqwest fails to build a client without CA certificates, and
              # the build sandbox has none.
              cacert
            ];
          };
        });

      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          # cargo-llvm-cov needs llvm-cov/llvm-profdata from the same LLVM major
          # version that rustc is built against.
          llvm = pkgs.rustc.llvmPackages.llvm;
          # Upstream test `issue520` fails in the nix build sandbox.
          cargo-llvm-cov = pkgs.cargo-llvm-cov.overrideAttrs (old: {
            checkFlags = (old.checkFlags or [ ]) ++ [ "--skip=issue520" ];
          });
        in {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [ bashInteractive pkg-config ];
            buildInputs = with pkgs; [
              deno
              doppler
              rustc
              cargo
              # Dev tooling to match the checks run in CI (test.yml):
              # `cargo fmt`, `cargo clippy`, and `cargo llvm-cov`.
              rustfmt
              clippy
              cargo-llvm-cov
              # Required to build the crate (reqwest -> openssl-sys).
              openssl
              # Required by the PGP import integration test.
              gnupg
            ];

            # Point cargo-llvm-cov at LLVM's coverage tools, since the nixpkgs
            # rustc does not ship the llvm-tools-preview component.
            LLVM_COV = "${llvm}/bin/llvm-cov";
            LLVM_PROFDATA = "${llvm}/bin/llvm-profdata";
          };
        });
    };
}
