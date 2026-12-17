# Codex

Before you start, complete the [shared steps](README.md#before-you-start) and [install Codex](https://learn.chatgpt.com/docs/codex/cli). Run `codex --version` to check that it's installed. You need Codex 0.134.0 or later.

## Point Codex at the gateway

Codex sends requests in the OpenAI Responses format. The model gateway serves this format at `/v1/responses` and translates it for the model server. Only `codex exec` works with the gateway: see [Interactive sessions don't work yet](#interactive-sessions-dont-work-yet). The setup needs one profile file.

1. Save this profile at `~/.codex/cairn.config.toml`. Replace the address with your `CAIRN_URL`, and the model ID and context limit with the values from [Find the model ID and context limit](README.md#find-the-model-id-and-context-limit).

   ```toml
   model = "openbmb/minicpm5-1b"
   model_provider = "cairn"
   model_context_window = 65536
   model_reasoning_summary = "none"
   web_search = "disabled"

   [features]
   goals = false

   [agents]
   enabled = false

   [tools.experimental_request_user_input]
   enabled = false

   [model_providers.cairn]
   name = "Cairn"
   base_url = "http://localhost:80/v1"
   wire_api = "responses"
   env_key = "CAIRN_API_KEY"
   ```

   | Setting | What it does |
   |---|---|
   | `model` | Your model ID. |
   | `model_provider` | Selects the `cairn` provider defined below. |
   | `model_context_window` | Your model's `context_window`. |
   | `model_reasoning_summary` | `"none"` turns off reasoning summaries. |
   | `web_search` | `"disabled"` turns off Codex's hosted web search tool, which the gateway rejects. |
   | `goals`, `agents`, `experimental_request_user_input` | Turn off the Codex tools of type `namespace`, which the gateway rejects. |
   | `base_url` | The gateway address with `/v1`. Write it in full: Codex doesn't read variables here. Codex adds `/responses` itself. |
   | `wire_api` | `"responses"` sends requests in the Responses format. |
   | `env_key` | Reads your key from `CAIRN_API_KEY` in the shell that starts Codex, so the file holds no key. |

   After you deploy a different recipe, update `model` and `model_context_window`.

2. On a CPU recipe, add `stream_idle_timeout_ms = 900000` to `[model_providers.cairn]`. The first reply can take about eight minutes, longer than Codex waits for a stream by default, and Codex retries five times before it shows an error.

3. Check the setup, in a shell where `CAIRN_API_KEY` is exported:

   ```sh
   codex exec --profile cairn --skip-git-repo-check "Reply with exactly: gateway-ok"
   ```

   A reply means Codex reaches the gateway. Codex also prints ``Model metadata for `…` not found``: this is expected, see [Troubleshooting](#model-metadata-for--not-found-defaulting-to-fallback-metadata).

   Run your own tasks the same way. Inside a Git repository, you can leave out `--skip-git-repo-check`. `codex exec` starts read-only: for tasks that change files, add `--sandbox workspace-write`. The CPU recipe's small model doesn't reliably finish tasks that use tools.

## Interactive sessions don't work yet

`codex --profile cairn` opens a session, and `/status` shows your model, but every message fails with `'tool type 'namespace'' is not supported for vllm`. The interactive session always sends a tool of type `namespace`, and no setting turns it off. The gateway can't translate this tool type for the model server yet.

## Trust the certificate (HTTPS, optional)

If you did [Trust the certificate](README.md#trust-the-certificate-https-optional), set this before you launch Codex:

```sh
export CODEX_CA_CERTIFICATE="$HOME/.cairn/caddy-root.crt"
```

To keep it for every launch, add the line to your shell's startup file. Set it in your shell, not in the profile.

## Troubleshooting

### Requests fail

#### ``Missing environment variable: `CAIRN_API_KEY`.``

`CAIRN_API_KEY` isn't exported in the shell that started Codex. Export it, then run Codex again.

#### `unexpected status 401 Unauthorized: {"detail":"Invalid API key"}`

The key is wrong or out of date. Export the right key, then run Codex again.

#### `unexpected status 404 Not Found: {"detail":"Not Found"}`

Check the address in `base_url`. It must end in `/v1`, because Codex adds `/responses`.

#### `'tool type '…'' is not supported for vllm`

The gateway translates each request for the model server and rejects the tools it can't translate. Check that the profile keeps `web_search = "disabled"` and the `[features]`, `[agents]`, and `[tools.experimental_request_user_input]` tables.

#### `Unknown or unsupported model '…'`

The gateway doesn't know the model ID. Copy it exactly as `/v1/models` lists it.

#### A TLS error naming an unknown issuer or a self-signed certificate

Codex doesn't trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional). The file must be a PEM bundle with one or more `CERTIFICATE` blocks.

#### `stream disconnected before completion: builder error`

`base_url` contains a variable or isn't a full address. Write the address in full.

#### `stream disconnected before completion: idle timeout waiting for SSE`

The model didn't start answering within five minutes, Codex's default (`stream_idle_timeout_ms`, `300000`). Codex retries five times before it shows this error. This happens on a CPU recipe, or while the model starts. Raise the limit in the provider table, for example `stream_idle_timeout_ms = 900000`.

### Settings don't take effect

#### ``Error: Not logged in. Run `codex login` or set CODEX_API_KEY.``

Codex didn't read the profile. Run with `--profile cairn`, and check the file name, `~/.codex/cairn.config.toml`: Codex doesn't warn about a misspelled profile. Codex ignores `model_provider` and `model_providers` in a project's `.codex/config.toml`.

### During a session

#### ``Model metadata for `…` not found. Defaulting to fallback metadata``

Codex has no catalog entry for a gateway model ID. The fallback can assume a larger context window than your model has, so check that `model_context_window` matches your model's `context_window`. If long sessions still reach the limit, set `model_auto_compact_token_limit` to compact earlier.

#### The model answers but never calls tools

The recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.

## More information

- Codex docs: [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference), [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced), and [Connect to a gateway](https://learn.chatgpt.com/docs/enterprise/connect-to-a-gateway).
- The gateway's [Codex guide](https://github.com/mozilla-ai/otari/blob/main/docs/codex.md) covers routing and usage imports.
