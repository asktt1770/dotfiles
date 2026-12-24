# Personal nix-darwin module: applies the homebrew personalisation declared in
# the repo-root personal.nix on top of the upstream-tracked system.nix. Keeping
# this separate means system.nix stays identical to upstream (no merge conflicts
# on the frequently-churning app lists).
{ lib, ... }:
let
  personal = import ../../../personal.nix;
in
{
  imports = [
    ./programs/neru
    ./programs/t3code
  ];

  # Appended to upstream's taps and casks (list options merge by concatenation).
  homebrew.taps = personal.homebrew.extraTaps;
  homebrew.casks = personal.homebrew.extraCasks;

  # Full override of upstream's masApps (see personal.nix for rationale).
  homebrew.masApps = lib.mkForce personal.homebrew.masApps;

  # macOS ships with the application firewall off and upstream never enables
  # it; stealth mode also stops the machine answering probes on public Wi-Fi.
  networking.applicationFirewall = {
    enable = true;
    enableStealthMode = true;
    # Otherwise any downloaded app with a valid signature gets inbound access
    # silently, which leaves the firewall little to filter.
    allowSignedApp = false;
  };

  # Host entries carry account names this public repository should not, so
  # they stay in an untracked file beside the generated ~/.ssh/config.
  home-manager.users.${personal.username}.programs.ssh.includes = [ "~/.ssh/config.local" ];
}
