{
  inputs,
  self,
  ...
}: {
  imports = [
    inputs.git-hooks.flakeModule
  ];
  perSystem = {
    config,
    lib,
    pkgs,
    ...
  }: let
    # Pulls lockfile data as json
    lockFile = self + "/flake.lock";
    lockData =
      if builtins.pathExists lockFile
      then builtins.fromJSON (builtins.readFile lockFile)
      else null;
    # Pulls reference branch right from lock file if it can
    getInputRef = name:
      if lockData != null && lockData.nodes ? ${name}
      then lockData.nodes.${name}.original.ref or name
      else name;
    # assembles a line that looks like the following
    # (shortsha | date of commit normalized to timezone) branch/label
    inputEchoCommands = let
      mkEcho = entry: let
        src = inputs.${entry.name};
        labelText =
          if entry ? label && entry.label != null
          then entry.label
          else getInputRef entry.name;
        rev =
          if src ? rev
          then src.shortRev
          else "dirty";
        dateCmd = "$(${pkgs.coreutils}/bin/date -d @${toString src.lastModified} '+%Y-%m-%d %H:%M:%S %Z')";
        rawLine = "(${rev} | ${dateCmd}) ${labelText}";
        escapedForDoubleQuotes = lib.replaceStrings ["\""] ["\\\""] rawLine;
      in "echo \"${escapedForDoubleQuotes}\"";
    in
      lib.concatStringsSep "\n" (map mkEcho [
        {name = "nixpkgs";}
        {name = "nixpkgs-unstable";}
        {
          name = "home-manager";
          label = "home-manager";
        }
        {
          name = "stylix";
          label = "stylix";
        }
      ]);
  in {
    pre-commit.settings = {
      src = ./.;
      hooks = {
        alejandra.enable = true;
        deadnix.enable = true;
        statix.enable = true;
      };
    };
    devShells.default = pkgs.mkShell {
      inputsFrom = [
        self.packages.${pkgs.stdenv.hostPlatform.system}.caddy-docker-proxy
        self.packages.${pkgs.stdenv.hostPlatform.system}.btrbk-mass-backup
      ];
      packages = with pkgs; [
        # General Development items
        git
        pre-commit
        sops

        # Go related items, helps with Caddy
        gopls
        golangci-lint

        # Nix build, inspection, and linting tools
        alejandra
        deadnix
        nh
        nix-output-monitor
        nixd
        nvd
        omnix
        statix
      ];
      shellHook = ''
        ${config.pre-commit.installationScript}
        echo "Zelec-Core devshell loaded"
        echo "--------------------------"
        ${inputEchoCommands}
        echo "--------------------------"
        echo "Go binary path: $(${pkgs.which}/bin/which go)"
        echo "Nix helper (nh): $(${pkgs.which}/bin/which nh)"
        echo "Nix version diff (nvd): $(${pkgs.which}/bin/which nvd)"
      '';
    };
  };
}
