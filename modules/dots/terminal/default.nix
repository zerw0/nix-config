{
  config,
  lib,
  pkgs,
  ...
}:
let
  settings = pkgs.writeText "terminal-ghostty.json" (
    builtins.toJSON (
      lib.getAttrs [
        "font-family"
        "font-size"
        "adjust-cell-height"
        "background"
        "background-opacity"
        "foreground"
        "cursor-color"
        "selection-background"
        "palette"
      ] config.programs.ghostty.settings
    )
  );
in
{
  home.activation.terminalProfile = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p "${config.xdg.configHome}/terminal"
    run /usr/bin/osascript -l JavaScript ${./apply-profile.js} \
      ${settings} "${config.xdg.configHome}/terminal"
  '';
}
