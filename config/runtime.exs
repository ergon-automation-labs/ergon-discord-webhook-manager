import Config

# The salt-rendered config lives in `/etc/bot_army/discord_webhook_manager.config.exs`, an
# Elixir `%{}` file. The launchd wrapper deliberately does not `source` it (`bot_wrapper.sh`
# skips the `.exs` branch), and this release's `sys.config` carries no env, so the only way
# a pillar knob reaches the beam is `ConfigLoader.load_config/0` + `put_env` here.
#
# Without this file every knob was inert — including the two Discord webhook URLs.
# `WebhookConfig.validate!/0` read `System.get_env/1`, got nil, and raised at boot: launchd
# restarted the app 39,893 times while nothing answered `bridge.discord.message.send`, so
# Synapse's Discord relays were published and silently dropped.
#
# Guarded off `:test`: a test run has no rendered file and no business reading the node's
# secrets.
if config_env() != :test do
  config_data = BotArmyLibraryRuntime.ConfigLoader.load_config()
  Application.put_env(:bot_army_library_runtime, :config_data, config_data)
end
