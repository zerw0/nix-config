{
  lib,
  config,
  ...
}:
let
  cfg = config.homelab.services.crowdsec;
  logDir = config.services.caddy.logDir;
  keyFile = "/var/lib/crowdsec-caddy/bouncer.env";
  # https://www.cloudflare.com/ips/
  cloudflareRanges = [
    "173.245.48.0/20"
    "103.21.244.0/22"
    "103.22.200.0/22"
    "103.31.4.0/22"
    "141.101.64.0/18"
    "108.162.192.0/18"
    "190.93.240.0/20"
    "188.114.96.0/20"
    "197.234.240.0/22"
    "198.41.128.0/17"
    "162.158.0.0/15"
    "104.16.0.0/13"
    "104.24.0.0/14"
    "172.64.0.0/13"
    "131.0.72.0/22"
    "2400:cb00::/32"
    "2606:4700::/32"
    "2803:f800::/32"
    "2405:b500::/32"
    "2405:8100::/32"
    "2a06:98c0::/29"
    "2c0f:f248::/32"
  ];
in
{
  options.homelab.services.crowdsec = {
    enable = lib.mkEnableOption "CrowdSec engine reading Caddy and sshd logs, enforced by the Caddy bouncer";
    lapiPort = lib.mkOption {
      type = lib.types.port;
      default = 8085; # 8080 is headscale on the VPS
    };
    whitelist = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "100.64.0.0/10" # tailnet
        "fd7a:115c:a1e0::/48"
      ];
      description = "CIDRs that are never banned.";
    };
  };

  # Every Caddy vhost: log files readable by the caddy group, and run the bouncer first.
  options.services.caddy.virtualHosts = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          config = lib.mkIf cfg.enable {
            logFormat = lib.mkOverride 900 ''
              output file ${logDir}/access-${name}.log {
                mode 0640
              }
            '';
            extraConfig = lib.mkBefore "crowdsec\n";
          };
        }
      )
    );
  };

  config = lib.mkIf cfg.enable {
    services.crowdsec = {
      enable = true;
      autoUpdateService = true;
      hub = {
        collections = [
          "crowdsecurity/linux"
          "crowdsecurity/sshd"
          "crowdsecurity/caddy"
          "crowdsecurity/base-http-scenarios"
          "crowdsecurity/http-cve"
        ];
        parsers = [ "crowdsecurity/whitelists" ];
        # never ban Cloudflare edge addresses (all proxied traffic arrives from them)
        postOverflows = [ "crowdsecurity/cdn-whitelist" ];
      };
      localConfig = {
        acquisitions = [
          {
            source = "file";
            filenames = [ "${logDir}/access-*.log" ];
            labels.type = "caddy";
          }
          {
            source = "journalctl";
            journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
            labels.type = "syslog";
          }
        ];
        parsers.s02Enrich = [
          {
            name = "homelab/whitelist";
            description = "Never ban the tailnet";
            whitelist = {
              reason = "homelab trusted ranges";
              cidr = cfg.whitelist;
            };
          }
        ];
      };
      settings = {
        general.api.server = {
          enable = true;
          listen_uri = "127.0.0.1:${toString cfg.lapiPort}";
        };
        lapi.credentialsFile = "/var/lib/crowdsec/state/local_api_credentials.yaml";
        capi.credentialsFile = "/var/lib/crowdsec/state/online_api_credentials.yaml";
      };
    };
    systemd.services.crowdsec.serviceConfig.SupplementaryGroups = [ "caddy" ];
    systemd.tmpfiles.rules = [
      "z ${logDir}/access-*.log 0640 caddy caddy -"
      # first install: `machines add` runs before `capi register` and needs the CAPI file to exist
      "f /var/lib/crowdsec/state/online_api_credentials.yaml 0640 crowdsec crowdsec -"
    ];

    # Bouncer API key. Generated independently of CrowdSec so Caddy can ALWAYS start;
    # registration with the LAPI happens separately and retries. Until it succeeds the
    # bouncer cannot fetch decisions and fails open (lets traffic through).
    systemd.services.crowdsec-caddy-bouncer-key = {
      description = "Generate the Caddy CrowdSec bouncer key";
      before = [ "caddy.service" ];
      wantedBy = [ "caddy.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "crowdsec-caddy";
        StateDirectoryMode = "0750";
      };
      script = ''
        if [ ! -s ${keyFile} ]; then
          umask 027
          echo "CROWDSEC_API_KEY=$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 40)" > ${keyFile}
        fi
        chgrp caddy /var/lib/crowdsec-caddy ${keyFile}
      '';
    };
    systemd.services.crowdsec-caddy-bouncer-register = {
      description = "Register the Caddy CrowdSec bouncer key with the LAPI";
      after = [
        "crowdsec.service"
        "crowdsec-caddy-bouncer-key.service"
      ];
      requires = [ "crowdsec-caddy-bouncer-key.service" ];
      wants = [ "crowdsec.service" ];
      wantedBy = [ "multi-user.target" ];
      path = [ "/run/current-system/sw" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = 30;
      };
      unitConfig.StartLimitIntervalSec = 0;
      script = ''
        cscli lapi status >/dev/null 2>&1 || { echo "LAPI not ready"; exit 1; }
        key=$(sed -n 's/^CROWDSEC_API_KEY=//p' ${keyFile})
        if ! cscli bouncers list -o raw | grep -q '^caddy-vps,'; then
          cscli bouncers add caddy-vps -k "$key" >/dev/null
          echo "registered caddy-vps"
        fi
      '';
    };

    services.caddy.globalConfig = ''
      order crowdsec first
      crowdsec {
        api_url http://127.0.0.1:${toString cfg.lapiPort}
        api_key {env.CROWDSEC_API_KEY}
        ticker_interval 15s
      }
      servers {
        trusted_proxies static ${lib.concatStringsSep " " cloudflareRanges}
        client_ip_headers CF-Connecting-IP X-Forwarded-For
      }
    '';
    systemd.services.caddy.serviceConfig.EnvironmentFile = [ "-${keyFile}" ];
  };
}
