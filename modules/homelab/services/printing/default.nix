{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.homelab.services.printing;
in
{
  options.homelab.services.printing = {
    enable = lib.mkEnableOption "CUPS print server, shared to the LAN";

    port = lib.mkOption {
      type = lib.types.port;
      default = 631;
      description = "IPP and web-interface port.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.printing = {
      enable = true;
      drivers = [ pkgs.brlaser ];
      listenAddresses = [ "*:${toString cfg.port}" ];
      # LAN only; tailnet clients arrive SNATed as 10.0.1.1 via the router.
      allowFrom = [
        "localhost"
        "10.0.1.0/24"
      ];
      browsing = true;
      defaultShared = true;
      webInterface = true;
      extraConf = ''
        DefaultEncryption Never
      '';
    };
  };
}
