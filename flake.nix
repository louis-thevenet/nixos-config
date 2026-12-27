{
  description = "NixOS config";
  inputs = {

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    niri = {
      url = "github:epireyn/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    command-center = {
      url = "git+https://git.ltvnt.com/louis-thevenet/quick-shell-launcher.git";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    impermanence.url = "github:nix-community/impermanence";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware.url = "github:NixOS/nixos-hardware";

    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wakatime-lsp = {
      url = "github:mrnossiom/wakatime-lsp";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    winapps = {
      url = "github:winapps-org/winapps";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    vault-tasks.url = "github:louis-thevenet/vault-tasks";
    portfolio = {
      url = "github:louis-thevenet/portfolio";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    yazelix = {
      url = "github:Yazelix/nova/stable";
    };

    xdp-termfilepickers = {
      url = "github:Guekka/xdg-desktop-portal-termfilepickers";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      ...
    }@inputs:
    let
      forEachSystem = nixpkgs.lib.genAttrs [
        "aarch64-linux"
        "x86_64-linux"
      ];
      forEachPkgs = f: forEachSystem (sys: f nixpkgs.legacyPackages.${sys});

      mkShell =
        system:
        nixpkgs.legacyPackages.${system}.mkShell {
          packages =
            with nixpkgs.legacyPackages.${system};
            with pkgs;
            [
              sops
              age
              just
            ]
            ++ [ pkgs.home-manager ];
        };
      mkNixosNew =
        host: system:
        nixpkgs.lib.nixosSystem {
          specialArgs = { inherit (self) inputs outputs; };
          modules = [
            ./hosts/${host}
          ];
        };

      mkHomeNew =
        host: system:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            overlays = builtins.attrValues self.overlays;
            config.allowUnfree = true;
          };
          extraSpecialArgs = { inherit (self) inputs outputs; };
          modules = [
            ./home/louis/${host}.nix
          ];
        };
    in
    {
      nix.nixPath = [ "nixpkgs=${nixpkgs}" ];
      formatter = forEachPkgs (pkgs: pkgs.nixfmt);

      devShells."x86_64-linux".default = mkShell "x86_64-linux";
      devShells."aarch64-linux".default = mkShell "aarch64-linux";

      packages = forEachPkgs (pkgs: import ./pkgs { inherit pkgs; });
      nixosModules = import ./modules/nixos;
      overlays = import ./overlays { inherit inputs; };
      nixosConfigurations = {
        akatosh = mkNixosNew "akatosh" "x86_64-linux";
        magnus = mkNixosNew "magnus" "x86_64-linux";
        dagon = mkNixosNew "dagon" "aarch64-linux";
        hermaeus = mkNixosNew "hermaeus" "x86_64-linux";
      };

      homeConfigurations = {
        "louis@akatosh" = mkHomeNew "akatosh" "x86_64-linux";
        "louis@magnus" = mkHomeNew "magnus" "x86_64-linux";
        "louis@dagon" = mkHomeNew "dagon" "aarch64-linux";
        "louis@hermaeus" = mkHomeNew "hermaeus" "x86_64-linux";
      };
    };
}
