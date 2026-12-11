# Codex

> [!IMPORTANT]
> Codex uses the OpenAI Responses API. OpenCairn serves it at `/api/v1/responses` and translates requests to Chat Completions for the local model server. The translation supports function tools and rejects unsupported Responses features. See [Troubleshooting](#troubleshooting).

## Table of contents

1. [Point Codex at the gateway](#point-codex-at-the-gateway)
1. [Match the context limit to the recipe](#match-the-context-limit-to-the-recipe)
1. [Trust the certificate (HTTPS, optional)](#trust-the-certificate-https-optional)
1. [After you deploy a different recipe](#after-you-deploy-a-different-recipe)
1. [Troubleshooting](#troubleshooting)

## Point Codex at the gateway

1. Save the example below at `~/.codex/cairn.config.toml`. Replace `<your-stack-address>` with the actual value of `CAIRN_URL` and keep `/api/v1`. For example, if `CAIRN_URL` is `http://localhost:80`, set `base_url` to `http://localhost:80/api/v1`. `base_url` must be a literal URL. Codex appends `/responses` itself. Set `model` to an ID from [Find available model ID](README.md#find-available-model-id) and `model_context_window` to the deployment's context limit ([Find the context limit](README.md#find-the-context-limit)). The example uses the [MiniCPM5-1B CPU recipe](../../recipes/cpu-any/MiniCPM5-1B/openbmb/vllm/model-server-config.yaml).

   ```toml
   model = "local:openbmb/MiniCPM5-1B"
   model_provider = "cairn"
   model_context_window = 65536
   model_reasoning_summary = "none"
   web_search = "disabled"

   [model_providers.cairn]
   name = "Cairn"
   base_url = "<your-stack-address>/api/v1"
   wire_api = "responses"
   env_key = "CAIRN_API_KEY"
   requires_openai_auth = false
   ```

   `model_provider` selects the custom provider. It authenticates with `CAIRN_API_KEY` from the shell that starts Codex. See [Export the API key](README.md#export-the-api-key). Keep `web_search = "disabled"` because the translation rejects Codex's hosted web search tool. `model_reasoning_summary = "none"` disables reasoning summaries.

1. Start Codex with the profile:

   ```sh
   codex --profile cairn
   ```

1. Run `/status` in the session and check the model and provider. Send `Reply with exactly: gateway-ok` to confirm that the gateway answers.

A profile named by `--profile` does not change `~/.codex/config.toml`. Codex reads the profile on top of that file. A plain `codex` launch keeps using the provider configured in `~/.codex/config.toml`. Profile files need Codex 0.134.0 or later.

Keep the top-level keys before the first table header. In TOML, keys after a `[model_providers.cairn]` header belong to that table. Codex then does not read them as top-level settings.

Codex sends `model` unchanged, so copy the gateway ID exactly and keep it in the profile. The `/model` picker uses the Codex catalog. Set `model_provider` and `model_providers` in the user profile because Codex ignores them in a project's `.codex/config.toml`.

For a non-interactive run, use the same profile:

```sh
codex exec --profile cairn "Reply with exactly: gateway-ok"
```

## Match the context limit to the recipe

Codex looks up context windows, reasoning options, and tool support by exact model name. When the gateway model ID is absent from the Codex catalog, Codex warns that it is using fallback metadata. The fallback metadata can give a context window larger than the deployed model supports. Codex then compacts the conversation too late.

Set `model_context_window` to the model server's configured limit in tokens. See [Find the context limit](README.md#find-the-context-limit).

Use `model_auto_compact_token_limit` to start compaction earlier if long sessions still reach the model's context limit. To give Codex full metadata for a model, point `model_catalog_json` at a catalog file built for your Codex version.

## Trust the certificate (HTTPS, optional)

If your HTTPS stack uses a self-signed certificate, copy the root certificate as described in [Trust the certificate](README.md#trust-the-certificate-https-optional). Point `CODEX_CA_CERTIFICATE` at that file:

```sh
export CODEX_CA_CERTIFICATE="$HOME/.cairn/caddy-root.crt"
```

The file must be a PEM bundle with one or more `CERTIFICATE` blocks. Codex reads the variable only from the environment of the process that starts Codex. `SSL_CERT_FILE` works as a fallback when `CODEX_CA_CERTIFICATE` is not set.

## After you deploy a different recipe

List the models again and update `model` and `model_context_window` in the profile. Start a new session to load the updated profile.

## Troubleshooting

- **Codex still uses OpenAI or asks for a ChatGPT login:** Codex did not read `model_provider` from the profile. Launch with `--profile cairn`, and check the key placement rules after [Point Codex at the gateway](#point-codex-at-the-gateway). Run `codex doctor` to inspect the configuration.
- **`404` for the endpoint:** check the hostname and API path in `base_url`. Codex appends `/responses` to reach `/api/v1/responses`.
- **`400` naming a Responses field:** the gateway translates the request to a chat completion. The translation rejects fields with no chat equivalent: hosted tools such as `web_search` or `file_search`, tool types other than `function`, and stateful fields such as `previous_response_id` or `context_management`. Keep `web_search = "disabled"`.
- **`invalid_model`, `model_not_found`, or `model_not_allowed`:** list the models your key can use and copy the full ID, including its provider prefix.
- **`401` or unauthorized requests:** check that `CAIRN_API_KEY` is exported in the shell that starts Codex and that the key is valid. See [Get an API key](../../README.md#get-an-api-key).
- **A warning about fallback model metadata:** this is expected when Codex has no catalog entry for the gateway model ID. Check that `model_context_window` matches the model server's configured limit.
- **A TLS error naming an unknown issuer or a self-signed certificate:** Codex does not trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional).
- **The model answers but never calls tools:** the recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.
- **The first request fails while a model cold-starts:** Codex waits five minutes for activity on a stream (`stream_idle_timeout_ms`, default `300000`). A cold model can take longer. Raise the limit in the provider table, for example `stream_idle_timeout_ms = 900000`.

For the full list of settings, see [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference), [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced), and [Connect to a gateway](https://learn.chatgpt.com/docs/enterprise/connect-to-a-gateway). The gateway's own [Codex guide](https://github.com/mozilla-ai/otari/blob/main/docs/codex.md) covers routing and usage imports.
