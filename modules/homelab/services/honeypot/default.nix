{ lib, config, ... }:
let
  cfg = config.homelab.services.honeypot;
  trapPorts = lib.concatMapStringsSep "," toString cfg.trapPorts;
  logPrefix = "HONEYPOT-TRAP: ";
in
{
  options.homelab.services.honeypot = {
    enable = lib.mkEnableOption "SSH tarpit and trap ports that feed fail2ban";
    tarpitPort = lib.mkOption {
      type = lib.types.port;
      default = 2222;
      description = "Public port for the endlessh-go SSH tarpit.";
    };
    trapPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      # telnet, SMB, MSSQL, MySQL, RDP, PostgreSQL, VNC, Redis, alt-HTTP admin
      default = [
        23
        445
        1433
        3306
        3389
        5432
        5900
        6379
        8291
      ];
      description = "Ports nothing listens on publicly; one SYN to any of them bans the source on all ports.";
    };
    banTime = lib.mkOption {
      type = lib.types.str;
      default = "1w";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.homelab.services.fail2ban.enable;
        message = "homelab.services.honeypot needs homelab.services.fail2ban";
      }
      {
        assertion = !(lib.elem cfg.tarpitPort cfg.trapPorts);
        message = "the tarpit port must not be a trap port (a ban would end the tarpit)";
      }
    ];

    # Tarpit: drips an endless SSH banner so scanners hang for hours.
    services.endlessh-go = {
      enable = true;
      port = cfg.tarpitPort;
      openFirewall = true;
      prometheus = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = 2112;
      };
      extraOptions = [
        "-interval_ms=10000"
        "-max_clients=4096"
        "-logtostderr"
        "-v=1"
      ];
    };

    # Trap ports: log new connections (one line per source per minute) to the kernel log, then drop.
    # The rules run before NixOS's final refuse rule in nixos-fw.
    networking.firewall.extraCommands = ''
      ip46tables -A nixos-fw -p tcp -m multiport --dports ${trapPorts} --syn \
        -m hashlimit --hashlimit-upto 1/min --hashlimit-burst 1 --hashlimit-mode srcip --hashlimit-name honeypot \
        -j LOG --log-prefix "${logPrefix}" --log-level 4
      ip46tables -A nixos-fw -p tcp -m multiport --dports ${trapPorts} -j DROP
    '';

    services.fail2ban.jails.honeypot = {
      filter.Definition = {
        failregex = "^.*${logPrefix}.* SRC=<ADDR> ";
        journalmatch = "_TRANSPORT=kernel";
      };
      settings = {
        enabled = true;
        backend = "systemd";
        maxretry = 1;
        findtime = "1d";
        bantime = cfg.banTime;
        banaction = "%(banaction_allports)s";
      };
    };
  };
}
