# Deep-merges `t3code.settings` from personal.nix into T3 Code's settings.json
# after the upstream-tracked home module has written its own, so that module
# stays identical to upstream. Its settings are a `let` binding rather than an
# option, so they cannot be overridden at evaluation time.
_:
let
  personal = import ../../../../../personal.nix;
in
{
  home-manager.users.${personal.username} =
    { pkgs, lib, ... }:
    let
      overridesJson = (pkgs.formats.json { }).generate "t3code-overrides.json" personal.t3code.settings;
    in
    {
      home.activation.applyPersonalT3codeSettings = lib.hm.dag.entryAfter [ "configureT3codeSettings" ] ''
        SETTINGS_FILE="$HOME/.t3/userdata/settings.json"
        TEMP_FILE="$(mktemp "$SETTINGS_FILE.XXXXXX")"
        # `*` merges objects recursively, with the right-hand side winning
        if ! ${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$SETTINGS_FILE" ${overridesJson} > "$TEMP_FILE"; then
          rm -f "$TEMP_FILE"
          exit 1
        fi
        chmod 644 "$TEMP_FILE"
        mv "$TEMP_FILE" "$SETTINGS_FILE"
      '';
    };
}
