{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.dots.cloud-tools.enable = lib.mkEnableOption "infrastructure workflow helpers (lefthook, lazyssh)";

  config = lib.mkIf config.dots.cloud-tools.enable {
    home.packages = with pkgs; [
      lefthook
      lazyssh
    ];
  };
}
