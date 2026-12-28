# █▄█ ▄▀▄ █▄ ▄█ ██▀ █   ▄▀▄ ██▄   █▀ █   ██▀ ██▀ ▀█▀
# █ █ ▀▄▀ █ ▀ █ █▄▄ █▄▄ █▀█ █▄█   █▀ █▄▄ █▄▄ █▄▄  █
# ──────────────────────────────────────────────────
# Root flake for managing the entire Nix-fleet.

{
  description = "Root flake for fleet management";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      nix-darwin,
      ...
    }:
    {
      nixosConfigurations = { };

      darwinConfigurations =
        builtins.mapAttrs
          (
            hostName: hostModule:
            nix-darwin.lib.darwinSystem {
              specialArgs = {
                inherit inputs hostName;
              };

              modules = [
                ./modules/common

                hostModule
              ];
            }
          )
          {
            voidkey = ./hosts/voidkey;
          };

      packages.aarch64-darwin = builtins.mapAttrs (_: host: host.system) inputs.self.darwinConfigurations;
    };
}
