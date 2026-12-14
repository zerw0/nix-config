{ lib, config, ... }:
let
  cfg = config.homelab.services.fail2ban;
in
{
  options.homelab.services.fail2ban = {
    enable = lib.mkEnableOption "fail2ban with escalating bans";
    ignoreIP = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "127.0.0.0/8"
        "::1"
        "100.64.0.0/10" # tailnet
        "fd7a:115c:a1e0::/48" # tailnet
      ];
      description = "Addresses that are never banned.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.fail2ban = {
      enable = true;
      maxretry = 5;
      bantime = "1h";
      inherit (cfg) ignoreIP;
      # Repeat offenders: 1h, 2h, 4h ... capped at 4 weeks, counted across all jails.
      bantime-increment = {
        enable = true;
        multipliers = "1 2 4 8 16 32 64 128 256";
        maxtime = "4w";
        overalljails = true;
      };
      jails.sshd.settings = {
        # port defaults to services.openssh.ports
        mode = "aggressive";
        backend = "systemd";
      };
    };
  };
}
