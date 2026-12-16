# deutschlandgpt-code für Nix

Nix-Flake für [DeutschlandGPT Code](https://dialog.deutschlandgpt.de/docs/code-cli),
den Coding-Agenten für das Terminal. Das Paket lädt das offizielle Release-Binary
und prüft es per SHA-256; der Code von DeutschlandGPT Code selbst liegt nicht in
diesem Repository.

Systeme: `x86_64-linux`, `aarch64-darwin`. Für `linux-arm64` gibt es upstream
noch kein Release.

## Direkt ausführen

```sh
nix run github:Saethox/deutschlandgpt-code -- login
nix run github:Saethox/deutschlandgpt-code
```

## In einer NixOS- oder home-manager-Konfiguration

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    deutschlandgpt-code = {
      url = "github:Saethox/deutschlandgpt-code";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, deutschlandgpt-code, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ({ pkgs, ... }: {
          environment.systemPackages = [
            deutschlandgpt-code.packages.${pkgs.stdenv.hostPlatform.system}.default
          ];
        })
      ];
    };
  };
}
```

`packages.<system>.default` ist bereits für die unfreie Lizenz freigeschaltet.
Wer stattdessen `overlays.default` nutzt, muss das Paket im eigenen nixpkgs
erlauben:

```nix
nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "deutschlandgpt-code";
```

## Updates

`deutschlandgpt-code update` und `/update` funktionieren hier nicht, weil der
Nix-Store schreibgeschützt ist. Stattdessen den Flake-Input aktualisieren:

```sh
nix flake update deutschlandgpt-code
```

Für Maintainer: `./update.sh` liest `stable/latest.json` von upstream und trägt
Version und Prüfsummen in `package.nix` ein.

Anmeldedaten liegen im Schlüsselbund oder in `~/.deutschlandgpt/credentials.json`
und bleiben bei Updates erhalten.
