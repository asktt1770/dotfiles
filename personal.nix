# Personal configuration — the single source of truth for user/machine-specific
# values. Upstream (ryoppippi/dotfiles) does NOT have this file, so syncing
# upstream never conflicts here. Keep all personalisation in this file (and the
# modules that read it) rather than editing upstream-tracked files directly.
{
  # Identity
  username = "asktt1770";
  githubId = "75629350"; # used for the GitHub noreply commit email

  homebrew = {
    # NOTE the asymmetry below: `extraCasks` is ADDITIVE (appended to upstream's
    # casks), while `masApps` is a FULL REPLACEMENT (mkForce). Adding to one is
    # not the same operation as adding to the other.

    # Taps ADDED on top of upstream's list, for the third-party casks below.
    extraTaps = [
      "y3owk1n/tap"
    ];

    # Casks ADDED on top of upstream's list (nix-darwin merges by list
    # concatenation, so these are appended to whatever upstream ships).
    extraCasks = [
      "alt-tab"
      "brave-browser"
      "drawio"
      "y3owk1n/tap/neru"
      "stats"
      "tailscale-app"
      "tldv"
    ];

    # Mac App Store apps — applied with lib.mkForce, i.e. this list FULLY
    # replaces upstream's masApps. Add entries here to install more; upstream's
    # own masApps additions are intentionally NOT inherited (full curation).
    masApps = {
      "Actions" = 1586435171;
      "AdGuard for Safari" = 1440147259;
      "Amphetamine" = 937984704;
      "Consent-O-Matic" = 1606897889;
      "Hush" = 1544743900;
      "Keynote" = 361285480;
      "Kindle" = 302584613;
      "LINE" = 539883307;
      "Pages" = 361309726;
      "Refined GitHub" = 1519867270;
      "Slack" = 803453959;
      "Spark" = 1176895641;
      "The Unarchiver" = 425424353;
      "uBlacklist for Safari" = 1547912640;
      "Userscripts" = 1463298887;
      "WhatsApp" = 310633997;
    };
  };

  # T3 Code settings.json keys deep-merged over upstream's after it writes them
  # (see nix/modules/darwin/programs/t3code).
  t3code.settings = {
    # Upstream defaults to its second Claude account, which is never signed in
    # here; claudeAgent is the ~/.config/claude profile this fork uses.
    defaultModelSelection.instanceId = "claudeAgent";
    branchNamePrefix = "asktt1770";

    # Upstream's labels and extra profiles describe its owner's accounts; this
    # fork signs in to ~/.config/claude only.
    providerInstances = {
      claudeAgent.displayName = "Claude";
      # T3 Code runs claude non-interactively, where Claude in Chrome ignores
      # its "Enabled by default" setting and turns on only with --chrome.
      claudeAgent.config.launchArgs = "--chrome";
      claudePersonal0.enabled = false;
      claudePersonal1.enabled = false;
    };
  };
}
