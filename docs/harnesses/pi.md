# Pi

Before you start, complete the [shared steps](README.md#before-you-start) and [install Pi](https://docs.pi.dev/latest/quickstart). Run `pi --version` to check that it's installed. You need Pi 0.81.0 or later.

## Point Pi at the gateway

We recommend the [pi-otari](https://github.com/mozilla-ai/pi-otari) extension from Mozilla AI, which reads the model list from the gateway. If you can't or would rather not install it, see [Without the extension](#without-the-extension).

1. Install the extension:

   ```sh
   pi install npm:@mozilla-ai/pi-otari
   ```

2. Start `pi` and run `/login otari`. Pick **Your own gateway…**, enter the value of `CAIRN_URL`, then paste your key. The extension checks the key before it saves it. It then shows `no default model is configured for provider "otari"`: step 4 selects one.

   Pi stores the address and the key in plain text in `~/.pi/agent/auth.json`. To remove both, run `/logout` and select **Otari**.

3. Set an output limit for your model in `~/.pi/agent/models.json`. Replace the model ID with the value from [Find the model ID and context limit](README.md#find-the-model-id-and-context-limit).

   ```json
   {
     "providers": {
       "otari": {
         "modelOverrides": {
           "openbmb/minicpm5-1b": {
             "maxTokens": 8192
           }
         }
       }
     }
   }
   ```

   | Setting | What it does |
   |---|---|
   | `modelOverrides` | Settings for your model. The key is your model ID. |
   | `maxTokens` | Caps the answer length. Keep it well below your model's `context_window`, so the prompt has room. The extension reads the context limit from the gateway. The gateway reports no output limit, so Pi assumes 16k output tokens without it. |

   After you deploy a different recipe, update the model ID and limit in `modelOverrides`, then open `/model` to refresh the list.

4. Check the setup. Run `/model` and select your model: the status line should show `Otari → openbmb/minicpm5-1b`. Then send `Reply with exactly: gateway-ok`. A reply means Pi reaches the gateway. On a CPU recipe, the first reply takes about two to three minutes.

## Launch without logging in

Instead of `/login otari`, pass the address and key when you launch Pi. Add `/api/v1` to the address:

```sh
OTARI_BASE_URL="$CAIRN_URL/api/v1" OTARI_API_KEY="$CAIRN_API_KEY" pi
```

A stored login overrides both variables. Run `/logout` and select **Otari** first.

## Trust the certificate (HTTPS, optional)

If you did [Trust the certificate](README.md#trust-the-certificate-https-optional), set this before you launch Pi:

```sh
export NODE_EXTRA_CA_CERTS="$HOME/.cairn/caddy-root.crt"
```

To keep it for every launch, add the line to your shell's startup file.

## Without the extension

List your model yourself in `~/.pi/agent/models.json`:

```json
{
  "$schema": "https://pi.dev/schemas/models.schema.json",
  "providers": {
    "cairn": {
      "name": "Cairn",
      "baseUrl": "http://localhost:80/v1",
      "api": "openai-completions",
      "apiKey": "$CAIRN_API_KEY",
      "models": [
        {
          "id": "openbmb/minicpm5-1b",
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

`id` is your model ID. `baseUrl` is the gateway address with `/v1`. Write it in full: Pi doesn't read variables there, unlike in `apiKey`. `contextWindow` is your model's `context_window`. Set `maxTokens` as in step 3 of [Point Pi at the gateway](#point-pi-at-the-gateway).

Start a session on the model:

```sh
pi --provider cairn --model openbmb/minicpm5-1b
```

Without the extension, the gateway doesn't group a run's requests into one session trace.

## Troubleshooting

### Requests fail

#### `rejected the API key (HTTP 401)` or `model discovery returned HTTP 401`

The gateway rejected the key. A key stored with `/login otari` overrides `OTARI_API_KEY`. Run `/login otari` again with a new key from [Get an API key](../../README.md#get-an-api-key), or run `/logout` and select **Otari** to use the variable.

#### `OTARI_BASE_URL must include the API prefix`

Add `/api/v1` to the address: use `$CAIRN_URL/api/v1`.

#### `Otari model discovery returned HTTP 404`

`OTARI_BASE_URL` has the API prefix twice. Use `$CAIRN_URL/api/v1`.

#### `OTARI_BASE_URL must use HTTPS; HTTP is allowed only for loopback hosts`

The extension accepts plain HTTP only for loopback addresses. Enable HTTPS on the stack. See [Enable HTTPS](../../README.md#enable-https-optional).

#### `self signed certificate in certificate chain` or another `CERT_` error

Pi doesn't trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional).

#### `400` on a prompt

The gateway rejected the request. The `detail` field of the message gives the reason.

### Settings don't take effect

#### `pi-otari requires Pi 0.81.0 or newer`

Run `pi update`, then restart Pi.

#### A removed model still shows in `/model`, or a new one is missing

The list is a cache. Open `/model` to refresh it.

### During a session

#### The model answers but never calls tools

The recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.

## More information

- Pi docs: [Models](https://docs.pi.dev/latest/models), [Models configuration](https://docs.pi.dev/latest/models-configuration), and [Compaction](https://docs.pi.dev/latest/compaction).
- The [pi-otari README](https://github.com/mozilla-ai/pi-otari#readme) covers every extension variable and error.
- The gateway's [Pi guide](https://github.com/mozilla-ai/otari/blob/main/docs/pi.md) covers session traces and the extension's other features.
