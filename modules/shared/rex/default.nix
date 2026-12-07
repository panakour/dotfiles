{ config, ... }:
{
  home-manager.users.${config.user} = {
    xdg.configFile = {
      "rex/init.lua".source = ./init.lua;
      "rex/sessionizer.lua".source = ./sessionizer.lua;
      "rex/claude_usage.lua".source = ./claude_usage.lua;
    };
  };
}
