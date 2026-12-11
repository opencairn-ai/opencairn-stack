# Pi

> [!IMPORTANT]
> Model discovery uses [pi-otari](https://github.com/mozilla-ai/pi-otari), an official extension from Mozilla AI. It needs pi 0.81.0 or later. To set up without the extension, see [Without the extension](#without-the-extension).

## Table of contents

1. [Add OpenCairn to Pi](#add-opencairn-to-pi)
1. [Match the context limit to the recipe](#match-the-context-limit-to-the-recipe)
1. [Trust the certificate (HTTPS, optional)](#trust-the-certificate-https-optional)
1. [After you deploy a different recipe](#after-you-deploy-a-different-recipe)
1. [Without the extension](#without-the-extension)
1. [Troubleshooting](#troubleshooting)

## Add OpenCairn to Pi

1. Install the extension:

   ```sh
   pi install npm:@mozilla-ai/pi-otari
   ```

   Run `pi update npm:@mozilla-ai/pi-otari` to get a newer version.

1. Start `pi` and run `/login otari`. Pick **Your own gateway…**. Enter the value of `CAIRN_URL` at the prompt. The extension adds `/api/v1` when you do not include it. Then paste your key from [Export the API key](README.md#export-the-api-key) at the secret prompt. The prompt is separate from the chat, so the key never reaches the model. The extension accepts plain HTTP only for loopback addresses, so a stack on another host needs HTTPS. See [Enable HTTPS](../../README.md#enable-https-optional).

   The extension checks the key against the gateway's model list before saving it. A wrong key or URL fails at login instead of on the first request. Pi stores the key and the gateway URL in `~/.pi/agent/auth.json`, a plaintext file with user-only permissions. Keep the file out of source control and out of backups that others can read. `/logout otari` removes both.

   For a non-interactive session, provide the gateway and the key through the environment instead. `OTARI_BASE_URL` must include the `/api/v1` prefix:

   ```sh
   OTARI_BASE_URL="$CAIRN_URL/api/v1" OTARI_API_KEY="$CAIRN_API_KEY" pi
   ```

   `OTARI_BASE_URL` only applies when no login is stored. A key stored with `/login otari` takes precedence over `OTARI_API_KEY`, and after a login, a change to `OTARI_BASE_URL` does nothing. To change to a different gateway, run `/login otari` again.

1. Run `/scoped-models`. Search for `otari`, enable the models you want, and press Ctrl+S to save the scope.

1. Run `/model` and select an `otari` model. The status line shows `Otari → <model-id>`. Prompt as usual.

The extension reads the model list from the gateway and caches it in `~/.pi/agent/models-store.json`. Pi refreshes the cache at startup, after `/login otari`, and whenever you open `/model`. `pi --list-models otari` prints the cached list without contacting the gateway.

OpenCairn does not enable the gateway's web tools. Stop the extension from declaring them:

```sh
export OTARI_WEB_SEARCH=off
export OTARI_WEB_FETCH=off
```

Each request carries pi's session id in an `Otari-Conversation-Id` header, so the gateway groups the requests of one run into a single session trace in the dashboard. The gateway's own guide, [pi](https://github.com/mozilla-ai/otari/blob/main/docs/pi.md), covers the extension's other features.

## Match the context limit to the recipe

The extension passes the gateway's `context_window` value to pi for each model. Pi falls back to 128k context tokens and 16k output tokens for any limit the gateway does not report. Automatic compaction uses the assumed numbers. Set the real limits with a `modelOverrides` entry in `~/.pi/agent/models.json`. The key is the model ID that `/model` shows:

```json
{
  "providers": {
    "otari": {
      "modelOverrides": {
        "local:openbmb/MiniCPM5-1B": {
          "contextWindow": 65536,
          "maxTokens": 8192
        }
      }
    }
  }
}
```

To read the context limit, see [Find the context limit](README.md#find-the-context-limit). Set `maxTokens` to a number that leaves room for the prompt inside that limit.

## Trust the certificate (HTTPS, optional)

For a stack with HTTPS, follow [Trust the certificate](README.md#trust-the-certificate-https-optional) in the shared steps. Pi runs on Node.js and has no background service, so the `NODE_EXTRA_CA_CERTS` export from that step applies to every request pi makes from that shell.

## After you deploy a different recipe

Open `/model` to fetch the models again. Or restart pi. Update any `modelOverrides` entries whose model ID or context limit changed.

## Without the extension

List the models yourself in `~/.pi/agent/models.json`. The configuration contains all model data, so the host can stay offline during setup. `id` is the ID from [Find available model ID](README.md#find-available-model-id). `baseUrl` is a literal address. Unlike `apiKey`, it does not read environment variables, so write the value of `CAIRN_URL` there, with the `/v1` suffix:

```json
{
  "$schema": "https://pi.dev/schemas/models.schema.json",
  "providers": {
    "cairn": {
      "name": "Cairn",
      "baseUrl": "<your-stack-address>/v1",
      "api": "openai-completions",
      "apiKey": "$CAIRN_API_KEY",
      "models": [
        {
          "id": "local:openbmb/MiniCPM5-1B",
          "name": "MiniCPM5 1B",
          "reasoning": true,
          "input": ["text"],
          "contextWindow": 65536,
          "maxTokens": 8192
        }
      ]
    }
  }
}
```

Pi sends the resolved key as `Authorization: Bearer`. Start a session on the model:

```sh
pi --provider cairn --model local:openbmb/MiniCPM5-1B
```

`/model` re-reads the file every time you open it. Add one model entry for each model your key can use. Set `contextWindow` as in [Find the context limit](README.md#find-the-context-limit), and `maxTokens` to a number that leaves room for the prompt inside it. Update the entries when you deploy a different recipe. Without the extension, requests carry no session id, so the gateway does not group the requests of one run into a single session trace.

## Troubleshooting

- **"pi-otari requires Pi 0.81.0 or newer":** run `pi update`, then restart pi.
- **No `otari` models in `/model`:** run `/scoped-models`, search for `otari`, enable models, and press Ctrl+S. If the scope lists no models, set `OTARI_MODELS` to one or more model IDs before starting pi.
- **Discovery returns `404`:** `OTARI_BASE_URL` has no API prefix, or has the prefix two times. Use `$CAIRN_URL/api/v1`. The extension's warning names the exact URL to set.
- **`401` or `403`:** the gateway rejected the key. A key stored with `/login otari` takes precedence over `OTARI_API_KEY`. Run `/logout otari` to fall back to the environment variable. Or log in again with a new key from [Get an API key](../../README.md#get-an-api-key).
- **A remote stack on plain HTTP is rejected:** the extension accepts HTTP only for loopback addresses. Enable HTTPS on the stack. See [Enable HTTPS](../../README.md#enable-https-optional).
- **`self signed certificate in certificate chain` or another `CERT_` error:** pi does not trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional).
- **"Otari refused its web search tool" or "web fetch tool":** OpenCairn does not enable these tools. Set `OTARI_WEB_SEARCH=off` and `OTARI_WEB_FETCH=off`.
- **`400 status code (no body)` on a prompt:** the gateway rejected the request. The gateway sends its reason in a `detail` field, but pi does not display it. A direct `curl` to `$CAIRN_URL/v1/chat/completions` shows the reason.
- **The model answers but never calls tools:** the recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.
- **A model that no longer exists still shows in `/model`, or a new model is missing:** the list is a cache. Open `/model` to refresh it.

For the full list of settings, see [Models](https://docs.pi.dev/latest/models), [Models configuration](https://docs.pi.dev/latest/models-configuration), and [Compaction](https://docs.pi.dev/latest/compaction). The [pi-otari README](https://github.com/mozilla-ai/pi-otari#readme) covers every extension variable and error.
