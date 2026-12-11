# OpenCode

> [!IMPORTANT]
> Model discovery uses [`opencode-models-discovery`](https://github.com/yuhp/opencode-models-discovery), a community plugin. It is maintained outside OpenCairn and OpenCode. It needs OpenCode 2.2.6 or later. To set up without the plugin, see [Without the plugin](#without-the-plugin).

## Table of contents

1. [Add OpenCairn to OpenCode](#add-opencairn-to-opencode)
1. [Match the context limit to the recipe](#match-the-context-limit-to-the-recipe)
1. [Trust the certificate (HTTPS, optional)](#trust-the-certificate-https-optional)
1. [After you deploy a different recipe](#after-you-deploy-a-different-recipe)
1. [Without the plugin](#without-the-plugin)
1. [Troubleshooting](#troubleshooting)

## Add OpenCairn to OpenCode

1. Add the `cairn` provider and the model-discovery plugin to your global configuration file, `~/.config/opencode/opencode.jsonc`:

   ```jsonc
   {
     "$schema": "https://opencode.ai/config.json",
     "plugins": ["opencode-models-discovery@2.4.0"],
     "providers": {
       "cairn": {
         "name": "Cairn",
         "env": ["CAIRN_API_KEY"],
         "package": "@opencode/ai/providers/openai-compatible",
         "settings": {
           "baseURL": "{env:CAIRN_URL}/v1",
           "modelsDiscovery": {
             "enabled": true,
             "smartModelName": true,
             "modelInfoFormat": "gproxy"
           }
         }
       }
     }
   }
   ```

   The `plugins` entry installs the plugin. OpenCode installs a missing package when the server starts. The exact version stays pinned; use `opencode-models-discovery@latest`, or a range such as `^2.4.0`, to follow new releases.

   The `opencode-models-discovery` plugin reads the list of available models from the gateway at startup. `{env:CAIRN_URL}` reads the address you exported with [Before you start](README.md#before-you-start). OpenCode expands this form when it loads the file; OpenCode does not expand a plain `$CAIRN_URL` in a JSON string.

1. Store the address and the key on the background server, then start OpenCode. The server keeps the environment from when it started, so an export in your shell does not reach a server that is already running. Or start OpenCode with `--standalone` to use the current shell's export:

   ```sh
   opencode service set env CAIRN_API_KEY "$CAIRN_API_KEY"
   opencode service set env CAIRN_URL "$CAIRN_URL"
   opencode service start
   ```

1. Run `/models` and select the `cairn/...` entry.

A discovered model keeps the ID the gateway reports. The entry for `local:openbmb/MiniCPM5-1B` is therefore `cairn/local:openbmb/MiniCPM5-1B`. `smartModelName` shows the model's own name next to the ID. Run `opencode models` to print the same list without a session.

## Match the context limit to the recipe

`modelInfoFormat: "gproxy"` passes the gateway's `context_window` field to OpenCode. OpenCode falls back to 200k context tokens and 32k output tokens for any limit the gateway does not report. Automatic compaction uses the assumed numbers. Set the real limits on the model entry to prevent this. The entry key is the model ID, the part after `cairn/`:

```jsonc
{
  "providers": {
    "cairn": {
      "models": {
        "local:openbmb/MiniCPM5-1B": {
          "limit": { "context": 65536, "output": 8192 }
        }
      }
    }
  }
}
```

To read the context limit, see [Find the context limit](README.md#find-the-context-limit). Set `output` to a number that leaves room for the prompt inside that limit.

## Trust the certificate (HTTPS, optional)

For a stack with HTTPS, follow [Trust the certificate](README.md#trust-the-certificate-https-optional) in the shared steps first. A shell export reaches the background server only when the server starts from your shell. To use the certificate in later sessions, store the path on the service:

```sh
opencode service set env NODE_EXTRA_CA_CERTS "$HOME/.cairn/caddy-root.crt"
opencode service start
```

Or start OpenCode with `--standalone` to use the current shell's export.

## After you deploy a different recipe

Run `/models-discovery-refresh` to fetch the models again. Or restart OpenCode. `models_discovery_status` shows what the plugin found for each provider. Update any model entry whose ID or context limit changed. The entry key is the model ID.

## Without the plugin

List the models yourself. The configuration contains all model data, so the host can stay offline during setup. `modelID` is the ID from [Find available model ID](README.md#find-available-model-id). The entry key is the name that `/models` shows:

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "model": "cairn/MiniCPM5-1B",
  "providers": {
    "cairn": {
      "name": "Cairn",
      "env": ["CAIRN_API_KEY"],
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": {
        "baseURL": "{env:CAIRN_URL}/v1"
      },
      "models": {
        "MiniCPM5-1B": {
          "modelID": "local:openbmb/MiniCPM5-1B",
          "capabilities": { "tools": true, "input": ["text"], "output": ["text"] },
          "limit": { "context": 65536, "output": 8192 }
        }
      }
    }
  }
}
```

Add one model entry for each model your key can use. Set `limit.context` as in [Find the context limit](README.md#find-the-context-limit), and `limit.output` to a number that leaves room for the prompt inside it. Update the entries when you deploy a different recipe.

## Troubleshooting

- **No `cairn/...` model in `/models`:** confirm the `plugins` entry names `opencode-models-discovery` and that `modelsDiscovery` sets `enabled: true`. `models_discovery_status` shows what the plugin found for each provider. It is missing when OpenCode did not load the plugin.
- **`modelsDiscovery` has no effect:** confirm the `plugins` entry loaded. Or convert an OpenCode 1 configuration to the OpenCode 2 format. OpenCode 2 reads `providers.<id>.settings.modelsDiscovery`. OpenCode 1 reads `provider.<id>.options.modelsDiscovery`.
- **A new key or address has no effect:** the background server keeps the environment from its startup, and the configuration reads both the key and the address from that environment. Run the commands in [Add OpenCairn to OpenCode](#add-opencairn-to-opencode) again and start the service again. Or start OpenCode with `--standalone` to use the current shell's export.
- **`self signed certificate in certificate chain` or another `CERT_` error:** OpenCode does not trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional).
- **Unauthorized requests:** the key is wrong or expired. Create a new key with [Get an API key](../../README.md#get-an-api-key).
- **The model answers but never calls tools:** the recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.
- **The first request fails while a model cold-starts:** OpenCode waits five minutes for response headers. A cold model can take longer. Increase the limit with `"headerTimeout": 900000` in `settings`.

For the full list of settings, see [Providers](https://opencode.ai/docs/providers/), [Models](https://opencode.ai/docs/models/), and [Network](https://opencode.ai/docs/network/#certificates).
