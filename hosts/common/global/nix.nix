{
  inputs,
  lib,
  config,
  ...
}:
{
  nix = {
    registry = lib.mapAttrs (_: value: { flake = value; }) inputs;
    nixPath = lib.mapAttrsToList (key: value: "${key}=${value.to.path}") config.nix.registry;
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
        "ca-derivations"
      ];
      auto-optimise-store = true;
      always-allow-substitutes = config.networking.hostName != "hermaeus";
      trusted-users = [ "louis" ];
      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
      ] ++ lib.optional (config.networking.hostName != "hermaeus") "https://nix.ltvnt.com";
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "nix.ltvnt.com-1:2fYmKDdnjcpN4BlbEdvBsP3pSUnnf37C+z8gWSsZNyo="
      ];
    };
  };
}
