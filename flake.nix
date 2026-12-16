{
  description = "GitHub Action to Fetch Information of its Runner";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    template-nix = {
      url = "github:Malix-Labs/Template-Nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
      };
    };
  };

  nixConfig = {
    extra-experimental-features = [
      "nix-command"
      "flakes"
      "pipe-operators"
    ];
    lint-url-literals = "warn";
    log-lines = 50;
  };

  outputs =
    inputs@{ flake-parts, template-nix, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ template-nix.flakeModules.default ];

      perSystem =
        { pkgs, ... }:
        {
          templateNix.devShell.packages = with pkgs; [
            nodejs_24
            gawk
            coreutils
          ];

          pre-commit.settings.hooks = {
            shfmt.enable = true;
            shellcheck.enable = true;
          };

          packages.test-runner = pkgs.writeShellApplication {
            name = "test-runner";
            runtimeInputs = [ pkgs.gh ];
            text = ''
              gh workflow run fetch.yml --ref "$(git rev-parse --abbrev-ref HEAD)"
              gh run watch
            '';
          };

          checks.test-suite =
            let
              testSrc = pkgs.lib.fileset.toSource {
                root = ./.;
                fileset = pkgs.lib.fileset.unions [
                  ./src
                  ./tests
                  ./action.yml
                ];
              };
            in
            pkgs.runCommand "test-suite"
              {
                nativeBuildInputs = with pkgs; [
                  nodejs_24
                  gawk
                  coreutils
                ];
              }
              ''
                export HOME=$TMPDIR
                cp -r ${testSrc}/* .
                chmod -R +w .
                ./tests/test_scenarios.sh
                touch $out
              '';
        };
    };
}
