# OpenCode

Before you start, complete the [shared steps](README.md#before-you-start) and [install OpenCode](https://opencode.ai/docs/). Run `opencode --version` to check that it's installed. You need OpenCode 2.2.6 or later. The `opencode.ai/install` script and the `opencode-ai` npm package install OpenCode 1, which this guide doesn't support.

## Point OpenCode at the gateway

We recommend the [`opencode-models-discovery`](https://github.com/yuhp/opencode-models-discovery) plugin, which reads the model list from the gateway. It's a community plugin, maintained outside OpenCairn and OpenCode. If you can't or would rather not install it, see [Without the plugin](#without-the-plugin). The setup needs one configuration file.

1. Add the `cairn` provider and the plugin to your global configuration file, `~/.config/opencode/opencode.jsonc`. Replace the model ID and limits with the values from [Find the model ID and context limit](README.md#find-the-model-id-and-context-limit).

   ```jsonc
   {
     "$schema": "https://opencode.ai/config.json",
     "model": "cairn/openbmb/minicpm5-1b",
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
             "modelInfoFormat": "gproxy"
           }
         },
         "models": {
           "openbmb/minicpm5-1b": {
             "limit": { "context": 65536, "output": 8192 }
           }
         }
       }
     }
   }
   ```

   | Setting | What it does |
   |---|---|
   | `model` | Starts OpenCode on your model. Without it, OpenCode starts on one of its own hosted models, outside your stack. |
   | `plugins` | Installs the plugin when OpenCode starts. The version is pinned; use `opencode-models-discovery@latest`, or a range such as `^2.4.0`, to follow new releases. |
   | `env` | Reads your key from `CAIRN_API_KEY`, so the file holds no key. |
   | `package` | OpenCode's provider for OpenAI-compatible APIs. |
   | `baseURL` | The gateway address with `/v1`. `{env:CAIRN_URL}` reads the address you exported; a plain `$CAIRN_URL` doesn't work here. |
   | `modelsDiscovery` | Reads the model list from the gateway at startup. `modelInfoFormat: "gproxy"` passes the gateway's `context_window` to OpenCode. |
   | `models` | Sets limits for your model. The key is your model ID. `limit.context` is your model's `context_window`. `limit.output` caps the answer length: keep it well below `limit.context`, so the prompt has room. The gateway reports no output limit, so OpenCode assumes 32k output tokens without it. |

   After you deploy a different recipe, update the model ID in `model` and `models`, and the limits, then restart OpenCode.

2. Store the address and the key on OpenCode's background server, then start it. You only need to do this once; run it again when the key or the address changes.

   ```sh
   opencode service set env CAIRN_API_KEY "$CAIRN_API_KEY"
   opencode service set env CAIRN_URL "$CAIRN_URL"
   opencode service start
   ```

   To skip the background server and use the variables exported in your current shell, start OpenCode with `opencode --standalone`.

3. Check the setup. Run `opencode models`: the list should show your model, such as `cairn/openbmb/minicpm5-1b`. In a session, `/models` lists it under **Cairn**. Then send `Reply with exactly: gateway-ok`. A reply means OpenCode reaches the gateway.

   On a CPU recipe, a full session can take longer than the gateway's 10-minute limit to answer, because OpenCode's default agent sends about 9,000 tokens of instructions and tool definitions. For a quick check of the connection, add an agent with a short prompt and no tools at the top level of `opencode.jsonc`:

   ```jsonc
   "agents": {
     "ping": {
       "mode": "primary",
       "system": "Answer in one short line.",
       "permissions": [{ "action": "*", "resource": "*", "effect": "deny" }]
     }
   }
   ```

   Then run:

   ```sh
   opencode run --agent ping -m cairn/openbmb/minicpm5-1b "Reply with exactly: gateway-ok"
   ```

## Trust the certificate (HTTPS, optional)

If you did [Trust the certificate](README.md#trust-the-certificate-https-optional), store this on the background server before you launch OpenCode:

```sh
opencode service set env NODE_EXTRA_CA_CERTS "$HOME/.cairn/caddy-root.crt"
opencode service start
```

With `opencode --standalone`, export the variable in your shell instead.

## Without the plugin

List your model yourself in `~/.config/opencode/opencode.jsonc`:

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
          "modelID": "openbmb/minicpm5-1b",
          "capabilities": { "tools": true, "input": ["text"], "output": ["text"] },
          "limit": { "context": 65536, "output": 8192 }
        }
      }
    }
  }
}
```

`modelID` is your model ID. The entry key, here `MiniCPM5-1B`, is the name `/models` shows. Set `limit` as in [Point OpenCode at the gateway](#point-opencode-at-the-gateway).

## Troubleshooting

### Requests fail

#### `Error: Invalid API key`

The key is wrong or expired. Create a new key with [Get an API key](../../README.md#get-an-api-key), then store it on the background server as in step 2.

#### `Error: Missing Otari-Key, Authorization, or x-api-key header`

OpenCode sent no key: `CAIRN_API_KEY` wasn't exported when you did step 2. Export it, then do step 2 of [Point OpenCode at the gateway](#point-opencode-at-the-gateway) again.

#### `self signed certificate in certificate chain` or another `CERT_` error

OpenCode doesn't trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional).

### Settings don't take effect

#### No `cairn/...` model in `opencode models`

Check that `models` lists your model ID. To see what the plugin found, run `/models-discovery-console` in a session. If the command is missing, OpenCode didn't load the plugin: check that `plugins` names `opencode-models-discovery` and that `modelsDiscovery` sets `enabled: true`.

#### `modelsDiscovery` has no effect

The configuration may use the OpenCode 1 format. OpenCode 2 reads `providers.<id>.settings.modelsDiscovery`; OpenCode 1 reads `provider.<id>.options.modelsDiscovery`.

#### A new key or address has no effect

The background server keeps the environment from when it started. Run the commands in step 2 of [Point OpenCode at the gateway](#point-opencode-at-the-gateway) again. Or start OpenCode with `opencode --standalone`.

### During a session

#### The model answers but never calls tools

The recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.

#### The first request fails while the model starts

OpenCode waits five minutes for response headers. A model that is still starting can take longer. Raise the limit with `"headerTimeout": 900000` in `settings`.

## More information

- OpenCode docs: [Providers](https://opencode.ai/docs/providers/), [Models](https://opencode.ai/docs/models/), and [Network](https://opencode.ai/docs/network/#certificates).
- Plugin: [`opencode-models-discovery`](https://github.com/yuhp/opencode-models-discovery).
