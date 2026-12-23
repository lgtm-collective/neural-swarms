{
  description = "neural-swarms: a minimal harness that gives birth to swarms of coding agents";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      pyproject = builtins.fromTOML (builtins.readFile ./pyproject.toml);
    in
    {
      packages = forAllSystems (
        pkgs:
        let
          python = pkgs.python312;
          neural-swarms = python.pkgs.buildPythonApplication {
            pname = pyproject.project.name;
            inherit (pyproject.project) version;
            pyproject = true;
            src = self;

            build-system = [ python.pkgs.hatchling ];
            dependencies = with python.pkgs; [
              pydantic
              pyyaml
            ];
            # nixpkgs may trail the minimum versions pinned in pyproject.toml
            pythonRelaxDeps = [
              "pydantic"
              "pyyaml"
            ];

            nativeCheckInputs = [ python.pkgs.pytestCheckHook ];
            preCheck = "export HOME=$(mktemp -d)";

            # On Linux, Claude Code and Codex agents are fenced with bubblewrap. It's appended
            # to PATH, so a system bwrap (e.g. Ubuntu's, with its AppArmor profile) still wins.
            makeWrapperArgs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
              "--suffix"
              "PATH"
              ":"
              (pkgs.lib.makeBinPath [ pkgs.bubblewrap ])
            ];

            pythonImportsCheck = [ "neural_swarms" ];

            meta = {
              inherit (pyproject.project) description;
              homepage = "https://github.com/lgtm-collective/neural-swarms";
              mainProgram = "neural-swarm";
            };
          };
        in
        {
          inherit neural-swarms;
          default = neural-swarms;
        }
      );

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = pkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default;
          meta.description = pyproject.project.description;
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.python312
            pkgs.uv
          ]
          ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.bubblewrap ];
          env = {
            UV_PYTHON = "${pkgs.python312}/bin/python3";
            UV_PYTHON_DOWNLOADS = "never";
          };
          shellHook = ''
            echo "neural-swarms dev shell: 'uv run neural-swarm --help', tests: 'uv run --with pytest pytest'"
          '';
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);
    };
}
