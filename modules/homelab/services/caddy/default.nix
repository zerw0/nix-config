{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.homelab.services.caddy;
in
{
  options.homelab.services.caddy = {
    enable = lib.mkEnableOption "Caddy reverse proxy";
    extraPlugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional Caddy plugins (module@version), on top of caddy-dns/cloudflare.";
    };
    pluginsHash = lib.mkOption {
      type = lib.types.str;
      default = "sha256-tubXIDCJnO2mvdnPlZclwDhNGaeeYLSt7lnni3+pXDo=";
      description = "Vendor hash for the plugin set; set it per host when extraPlugins changes.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.caddy = {
      enable = true;
      email = "me@zerw.xyz";
      package = pkgs.caddy.withPlugins {
        plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ] ++ cfg.extraPlugins;
        hash = cfg.pluginsHash;
      };
      globalConfig = ''
        acme_dns cloudflare {env.CLOUDFLARE_API_TOKEN}
      '';
    };

    systemd.services.caddy.serviceConfig.EnvironmentFile = [
      config.homelab.cloudflare.dnsCredentialsFile
    ];
  };
}
