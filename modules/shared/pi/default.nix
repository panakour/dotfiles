{ config, ... }:
{
  # Pi (https://pi.dev) itself is installed outside nix:
  #   curl -fsSL https://pi.dev/install.sh | sh
  #
  # ~/.pi/agent/settings.json can't be a nix-store symlink: pi writes its own
  # state there (deviceId, changelog versions, ...). Instead, the keys declared
  # in ./settings.json are merged over the existing file on every switch.
  # Declared keys win (arrays are replaced, so `packages` is fully declarative);
  # everything else pi wrote is kept. Pi installs missing packages on next start.
  home-manager.users.${config.user} =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      home.activation.piSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        target="${config.home.homeDirectory}/.pi/agent/settings.json"
        run mkdir -p "$(dirname "$target")"
        [ -s "$target" ] || run sh -c "echo '{}' > '$target'"
        tmp="$(mktemp)"
        if ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$target" ${./settings.json} > "$tmp"; then
          run cp "$tmp" "$target"
        else
          echo "pi: could not merge settings into $target, leaving it untouched" >&2
        fi
        rm -f "$tmp"
      '';
    };
}
