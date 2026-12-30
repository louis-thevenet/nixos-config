{
  description = "NixOS config";
  inputs = {

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Keep the phone's libcamera and kernel patches on the tested revision.
    nixpkgs-phone.url = "github:NixOS/nixpkgs/04906337b6d53e8bb0eaf0470ae9f070a4d4eb55";
    mobile-nixos = {
      url = "github:louis-thevenet/mobile-nixos/a626324b059a";
      flake = false;
    };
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
              android-tools
              nix-output-monitor
              e2fsprogs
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
        host: system: hostNixpkgs:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import hostNixpkgs {
            inherit system;
            overlays = builtins.attrValues self.overlays;
            config.allowUnfree = true;
          };
          extraSpecialArgs = { inherit (self) inputs outputs; };
          modules = [
            ./home/louis/${host}.nix
          ];
        };

      mkPhone =
        {
          install ? false,
          debug ? false,
          buildKernelOn ? "x86_64-linux",
        }:
        inputs.nixpkgs-phone.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = { inherit (self) inputs outputs; };
          modules = [
            (if install then ./hosts/enchilada/install.nix else ./hosts/enchilada)
            {
              mobile = {
                adbd.enable = debug;
                boot.stage-1 = {
                  kernel.buildOn = buildKernelOn;
                  shell.shellOnFail = debug;
                };
              };
            }
          ];
        };
    in
    {
      nix.nixPath = [ "nixpkgs=${nixpkgs}" ];
      formatter = forEachPkgs (pkgs: pkgs.nixfmt);

      devShells."x86_64-linux".default = mkShell "x86_64-linux";
      devShells."aarch64-linux".default = mkShell "aarch64-linux";

      packages = forEachPkgs (
        pkgs:
        (import ./pkgs { inherit pkgs; })
        // nixpkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
          phone-images =
            self.nixosConfigurations.enchilada-install.config.mobile.outputs.android.android-fastboot-images;
          phone-boot-image = self.nixosConfigurations.enchilada.config.mobile.outputs.android.android-bootimg;
          phone-debug-boot-image =
            self.nixosConfigurations.enchilada-debug.config.mobile.outputs.android.android-bootimg;
          phone-kernel = self.nixosConfigurations.enchilada.config.mobile.boot.stage-1.kernel.package;
          phone-vm = pkgs.writeShellApplication {
            name = "phone-vm";
            runtimeInputs = [
              pkgs.sops
              pkgs.coreutils
            ];
            text = ''
              umask 077
              PHONE_VM_CREDENTIALS=$(mktemp -d)
              export PHONE_VM_CREDENTIALS
              trap 'rm -rf -- "$PHONE_VM_CREDENTIALS"' EXIT
              sops decrypt --extract '["phone-pin"]' ${./hosts/common/secrets.yaml} > "$PHONE_VM_CREDENTIALS/password-hash"
              ${self.nixosConfigurations.enchilada-vm.config.system.build.vm}/bin/run-enchilada-vm-vm "$@"
            '';
          };
        }
      );
      nixosModules = import ./modules/nixos;
      overlays = import ./overlays { inherit inputs; };
      nixosConfigurations = {
        akatosh = mkNixosNew "akatosh" "x86_64-linux";
        magnus = mkNixosNew "magnus" "x86_64-linux";
        dagon = mkNixosNew "dagon" "aarch64-linux";
        hermaeus = mkNixosNew "hermaeus" "x86_64-linux";
        enchilada = mkPhone { };
        enchilada-native = mkPhone { buildKernelOn = null; };
        enchilada-install = mkPhone { install = true; };
        enchilada-debug = mkPhone {
          install = true;
          debug = true;
        };
        enchilada-vm = inputs.nixpkgs-phone.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit (self) inputs outputs; };
          modules = [ ./hosts/enchilada/vm.nix ];
        };
      };

      homeConfigurations = {
        "louis@akatosh" = mkHomeNew "akatosh" "x86_64-linux" nixpkgs;
        "louis@magnus" = mkHomeNew "magnus" "x86_64-linux" nixpkgs;
        "louis@dagon" = mkHomeNew "dagon" "aarch64-linux" nixpkgs;
        "louis@hermaeus" = mkHomeNew "hermaeus" "x86_64-linux" nixpkgs;
        "louis@enchilada" = mkHomeNew "enchilada" "aarch64-linux" inputs.nixpkgs-phone;
      };
    };
}
