{
  config,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./disk-config.nix
    ./boot.nix
    ./networking.nix
    ./tailscale.nix
    ./secrets.nix
  ];

  system.stateVersion = "25.11";

  # Remove when the pinned nixpkgs delivers the NGINX2Root fixes.
  nixpkgs.overlays = [
    (final: prev: {
      nginx = final.nginxStable;
      nginxStable =
        if prev.lib.versionOlder prev.nginxStable.version "1.30.7" then
          prev.nginxStable.overrideAttrs {
            version = "1.30.7";
            src = prev.fetchurl {
              url = "https://nginx.org/download/nginx-1.30.7.tar.gz";
              hash = "sha256-JWW1yDcFDpWPcPsPc8SOK8pFQq00n9NW9G+wxyYQvG4=";
            };
          }
        else
          prev.nginxStable;
    })
  ];

  age.secrets.hashedUserPassword.file = "${inputs.secrets}/hashedUserPassword.age";
  users.users.hdjenkov.hashedPasswordFile = config.age.secrets.hashedUserPassword.path;

  virtualisation.podman.enable = true;
  virtualisation.podman.dockerSocket.enable = true;
  virtualisation.oci-containers.backend = "podman";

  environment.systemPackages = [ pkgs.ghostty.terminfo ];

  homelab.enable = true;
  homelab.cloudflare.dnsCredentialsFile = config.age.secrets.cloudflareApiToken.path;

  homelab.services.caddy = {
    enable = true;
    extraPlugins = [ "github.com/hslatman/caddy-crowdsec-bouncer@v0.15.1" ];
    pluginsHash = "sha256-8eRp3RW5d4Zzawz0XuVtmG/6ijJp7ZNHK8syt1ZrWnI=";
  };
  homelab.services.crowdsec.enable = true;
  homelab.services.postgresql.enable = true;
  homelab.services.forgejo.enable = true;
  homelab.services.forgejo-runner.enable = true;
  age.secrets.headscaleOidcSecret = {
    file = "${inputs.secrets}/headscaleOidcSecret.age";
    owner = "headscale";
  };
  homelab.services.headscale = {
    enable = true;
    policyMode = "database";
    manageConfigInHeadplane = true;
    nameservers = [
      "10.0.1.1"
      "94.140.14.14" # AdGuard public DNS: filtered fallback when the home router is down
    ];
    oidc = {
      enable = true;
      clientId = "e3c2f28f-3b84-4eca-9ddd-743b60a1111b";
      clientSecretFile = config.age.secrets.headscaleOidcSecret.path;
    };
    policy = {
      tagOwners."tag:private" = [ "group:admin" ];
      tagOwners."tag:headplane-agent" = [ "group:admin" ];
      groups = {
        "group:admin" = [ "hdjenkov@" ];
        "group:family" = [
          "georgieva@"
          "acid@"
          "lstoilov@"
          "m1rt0c1r9@"
          "petrovv@"
        ];
      };
      hosts = {
        zenit = "10.0.1.10/32";
        hass = "10.0.1.202/32";
        router = "10.0.1.1/32";
      };
      # Mirrors the live database policy (headscale policy get), synced 2026-12-14.
      acls = [
        {
          action = "accept";
          src = [ "group:admin" ];
          dst = [ "*:*" ];
        }
        {
          action = "accept";
          src = [ "group:family" ];
          dst = [
            "zenit:443"
            "hass:443"
            "autogroup:self:*"
          ];
        }
        {
          action = "accept";
          src = [ "autogroup:member" ];
          dst = [ "router:53" ];
        }
        {
          action = "accept";
          src = [ "autogroup:member" ];
          dst = [ "autogroup:internet:*" ];
        }
      ];
    };
  };
  homelab.services.headplane = {
    enable = true;
    agent.enable = true;
    requireExistingDatabase = true;
  };
  homelab.services.pocket-id = {
    enable = true;
    encryptionKeyFile = config.age.secrets.pocketIdEncryptionKey.path;
  };
  homelab.services.uptime-kuma.enable = true;
  homelab.services.fail2ban.enable = true;
  homelab.services.honeypot.enable = true;
  homelab.services.frps = {
    enable = true;
    tokenFile = config.age.secrets.frpsToken.path;
    tunneledHosts = {
      "immich.chopapi.xyz" = {
        port = 7001;
      };
      "nc.chopapi.xyz" = {
        port = 7002;
        caddyExtra = ''
          redir /.well-known/caldav  https://nc.chopapi.xyz/remote.php/dav/ 301
          redir /.well-known/carddav https://nc.chopapi.xyz/remote.php/dav/ 301
        '';
        extraConfig = ''
          header_up X-Forwarded-For {remote_host}
          header_up X-Forwarded-Proto {scheme}
          header_up X-Real-IP {remote_host}
          transport http {
            tls
            tls_insecure_skip_verify
          }'';
      };
    };
  };
  homelab.services.website.enable = true;
  homelab.services.epicgames-freegames.enable = true;
  homelab.services.motd.enable = true;
  homelab.services.fmbot = {
    enable = true;
    secretsFile = config.age.secrets.fmbotEnv.path;
  };
}
