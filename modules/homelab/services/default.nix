{ ... }:
{
  imports = [
    ./caddy
    ./postgresql
    ./forgejo
    ./forgejo-runner
    ./uptime-kuma
    ./headscale
    ./headplane
    ./pocket-id
    ./frps
    ./website
    ./epicgames-freegames
    ./fmbot
    ./motd
    ./printing
    ./scanning
    ./glances
    ./kiosk
    ./home-assistant
    ./mosquitto
    ./fail2ban
    ./honeypot
    ./crowdsec
  ];
}
