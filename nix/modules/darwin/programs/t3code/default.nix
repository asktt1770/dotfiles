# T3 Code's settings and the fork's themes from `themes/`. Upstream moved its
# T3 Code module into a private overlay, so this fork owns the whole setup.
_:
let
  personal = import ../../../../../personal.nix;
in
{
  home-manager.users.${personal.username} =
    { lib, ... }:
    {
      imports = [ ./home.nix ];

      # T3 Code skips symlinked theme files, so the themes are copied rather
      # than linked with home.file.
      home.activation.installPersonalT3codeThemes = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        THEMES_DIR="$HOME/.t3/userdata/themes"
        run mkdir -p "$THEMES_DIR"
        for theme in ${./themes}/*.json; do
          run install -m 644 "$theme" "$THEMES_DIR/$(basename "$theme")"
        done
      '';
    };
}
