{ config, ... }:
let
  inherit (config) user devops;
in
{
  home-manager.users.${user} =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin isAarch64;
      mise = "${config.home.homeDirectory}/.local/bin/mise";
      arch = if isAarch64 then "arm64" else "x64";
      asset = if isDarwin then "mise-latest-macos-${arch}" else "mise-latest-linux-${arch}-musl";
    in
    {
      home.activation.installMise = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ ! -x "${mise}" ]; then
          run ${lib.getExe pkgs.curl} -fsSL --create-dirs \
            --cacert ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
            -o "${mise}" https://mise.jdx.dev/${asset} \
            && run chmod +x "${mise}" \
            || echo "mise: install failed, retrying on next switch" >&2
        fi
      '';

      programs.fish = {
        interactiveShellInit = ''
          test -x "${mise}"; and "${mise}" activate fish | source
        '';
        completions.mise = "mise completion fish | source";
      };

      xdg.configFile."mise/config.toml".source = (pkgs.formats.toml { }).generate "mise-config" {
        settings = {
          trusted_config_paths = [ "~/learnworlds-worktrees" ];
          go.set_gobin = false;
        };
        tools = {
          usage = "latest";
          python = "latest";
          uv = "latest";
          node = "latest";
          go = "latest";
          opencode = "latest";
          codex = "latest";
          imagemagick = "latest";
          mkcert = "latest";
          yt-dlp = "latest";
          opentofu = "latest";
          packer = "latest";
          hcloud = "latest";
          mago = "latest";
          gh = "latest";
          stripe = "latest";
          "1password-cli" = "latest";
          just = "latest";
          jq = "latest";
          atuin = "latest";
          rust = {
            version = "latest";
            components = "rust-analyzer";
          };
          zig = "0.16.0";
          "cargo:https://github.com/panakour/herdr" = {
            version = "rev:c0ad66e89cdb26aa2b0f4793fecfa65984c266fc";
            locked = true;
          };
          "github:karol-broda/snitch" = "latest";
          "github:psviderski/uncloud" = {
            version = "latest";
            matching = "uc_";
          };
        }
        // lib.optionalAttrs devops.enable {
          kubectl = "latest";
          kustomize = "latest";
          k3d = "latest";
          kubie = "latest";
          k9s = "latest";
          stern = "latest";
        };
      };
    };
}
