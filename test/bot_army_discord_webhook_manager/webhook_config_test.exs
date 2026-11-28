defmodule BotArmyDiscordWebhookManager.WebhookConfigTest do
  # `async: false`: these tests set `:config_data` on the shared `:bot_army_library_runtime`
  # app env and touch process env vars — neither is per-process state.
  use ExUnit.Case, async: false
  @moduletag :core

  alias BotArmyDiscordWebhookManager.WebhookConfig

  @config_key :config_data
  @app :bot_army_library_runtime
  @alerts_url "https://discord.com/api/webhooks/alerts-test"
  @tavern_url "https://discord.com/api/webhooks/tavern-test"

  setup do
    previous = Application.get_env(@app, @config_key)

    on_exit(fn ->
      if is_nil(previous) do
        Application.delete_env(@app, @config_key)
      else
        Application.put_env(@app, @config_key, previous)
      end
    end)

    :ok
  end

  defp put_config(values) do
    Application.put_env(@app, @config_key, values)
  end

  describe "channel_for_bot/1" do
    test "routes dispatcher to alerts" do
      assert WebhookConfig.channel_for_bot("dispatcher") == "alerts"
    end

    test "routes synapse to tavern" do
      assert WebhookConfig.channel_for_bot("synapse") == "tavern"
    end

    test "routes unknown bot to tavern default" do
      assert WebhookConfig.channel_for_bot("unknown_bot") == "tavern"
    end
  end

  describe "url_for_channel/1" do
    test "reads the URL from the salt-rendered config file, not the process env" do
      # The launchd wrapper cannot `source` an `.exs` file, so this is the only path a real
      # deployment has: config data present, env absent.
      System.delete_env("DISCORD_WEBHOOK_TAVERN")
      put_config(%{"DISCORD_WEBHOOK_TAVERN" => @tavern_url})

      assert WebhookConfig.url_for_channel("tavern") == @tavern_url
    end

    test "prefers the rendered config over a stale env var" do
      System.put_env("DISCORD_WEBHOOK_TAVERN", "https://discord.com/api/webhooks/stale")
      put_config(%{"DISCORD_WEBHOOK_TAVERN" => @tavern_url})

      assert WebhookConfig.url_for_channel("tavern") == @tavern_url
    end

    test "falls back to the env var when the config file omits the key" do
      put_config(%{})
      System.put_env("DISCORD_WEBHOOK_TAVERN", @tavern_url)

      assert WebhookConfig.url_for_channel("tavern") == @tavern_url
    end

    test "an empty rendered value is not a URL" do
      System.delete_env("DISCORD_WEBHOOK_TAVERN")
      put_config(%{"DISCORD_WEBHOOK_TAVERN" => ""})

      assert WebhookConfig.url_for_channel("tavern") == nil
    end

    test "returns nil when neither source has the key" do
      put_config(%{})
      System.delete_env("DISCORD_WEBHOOK_MISSING")

      assert WebhookConfig.url_for_channel("missing") == nil
    end
  end

  describe "validate!/0" do
    test "passes when both channels resolve from the rendered config" do
      System.delete_env("DISCORD_WEBHOOK_ALERTS")
      System.delete_env("DISCORD_WEBHOOK_TAVERN")

      put_config(%{
        "DISCORD_WEBHOOK_ALERTS" => @alerts_url,
        "DISCORD_WEBHOOK_TAVERN" => @tavern_url
      })

      assert WebhookConfig.validate!() == :ok
    end

    test "raises and names every channel that has no URL" do
      System.delete_env("DISCORD_WEBHOOK_ALERTS")
      System.delete_env("DISCORD_WEBHOOK_TAVERN")
      put_config(%{"DISCORD_WEBHOOK_ALERTS" => @alerts_url})

      error = assert_raise RuntimeError, fn -> WebhookConfig.validate!() end

      assert error.message =~ "Missing Discord webhook URLs for channels"
      assert error.message =~ ~s("tavern")
      refute error.message =~ ~s("alerts")
    end
  end
end
