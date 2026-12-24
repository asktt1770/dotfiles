{ pkgs, ... }:
{
  home.packages = [
    pkgs.llm-agents.antigravity-cli
    pkgs.llm-agents.grok
    pkgs.llm-agents.opencode
    pkgs.llm-agents.pi
    pkgs.t3-limits
  ];
}
