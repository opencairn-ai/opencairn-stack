# Claude Code

> [!IMPORTANT]
> Anthropic does not support Claude Code with non-Claude models ([Other LLM gateways](https://code.claude.com/docs/en/llm-gateway)). Prompt caching, extended thinking, and server-side tools depend on the deployed model.

## Table of contents

1. [Point Claude Code at the gateway](#point-claude-code-at-the-gateway)
1. [Match the context limit to the recipe](#match-the-context-limit-to-the-recipe)
1. [Trust the certificate (HTTPS, optional)](#trust-the-certificate-https-optional)
1. [After you deploy a different recipe](#after-you-deploy-a-different-recipe)
1. [Troubleshooting](#troubleshooting)

## Point Claude Code at the gateway

Claude Code sends requests in the Anthropic Messages format. The model gateway serves this format at `/v1/messages`. The setup needs one profile file and one launch command.

1. Set **Mismatched `user` field** to **Always accept** on the key that `CAIRN_API_KEY` holds. The setting is under **More options** in the key form. Claude Code puts its own value in the request's `metadata.user_id` field. With the default setting, the key rejects every request with `403`. The gateway charges the spend to the key's own user either way.
1. Save a profile at `~/.claude/cairn.json`. The profile below holds no address. Claude Code does not expand variables in a settings file; it copies `env` values as written. The address therefore comes from the launch command in the next step. Use a model ID from [Find available model ID](README.md#find-available-model-id):

   ```json
   {
     "env": {
       "ANTHROPIC_MODEL": "local:openbmb/MiniCPM5-1B",
       "ANTHROPIC_DEFAULT_OPUS_MODEL": "local:openbmb/MiniCPM5-1B",
       "ANTHROPIC_DEFAULT_SONNET_MODEL": "local:openbmb/MiniCPM5-1B",
       "ANTHROPIC_DEFAULT_HAIKU_MODEL": "local:openbmb/MiniCPM5-1B",
       "CLAUDE_CODE_MAX_CONTEXT_TOKENS": "65536",
       "CLAUDE_CODE_MAX_OUTPUT_TOKENS": "8192",
       "CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS": "1"
     },
     "modelPicker": {
       "replaceBuiltInOptions": true,
       "options": [
         { "model": "local:openbmb/MiniCPM5-1B", "label": "MiniCPM5 1B" }
       ]
     }
   }
   ```

   The three family variables set the model for requests that ask for a tier. Background calls use `ANTHROPIC_DEFAULT_HAIKU_MODEL`. Subagents use the family model of their assigned tier. Claude Code asks for up to 32k output tokens for a model ID it does not recognize, and the model server rejects a request whose prompt and answer together pass the context limit. `CLAUDE_CODE_MAX_OUTPUT_TOKENS` caps the answer. `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` removes the pre-release `anthropic-beta` headers and their related body fields from requests. The gateway rejects these fields when the model server does not support the Anthropic format natively. See [Troubleshooting](#troubleshooting).

1. Start Claude Code with the profile. Pass the address from `CAIRN_URL` and the key you exported with [Export the API key](README.md#export-the-api-key):

   ```sh
   ANTHROPIC_BASE_URL="$CAIRN_URL" ANTHROPIC_AUTH_TOKEN="$CAIRN_API_KEY" claude --settings ~/.claude/cairn.json
   ```

   Claude Code adds `/v1/messages` to the address itself, so `CAIRN_URL` carries no suffix.

1. Run `/status` in the session. Check the model line. Run `/model`. Check that the picker lists the rows from `modelPicker`.

A profile named by `--settings` does not change `~/.claude/settings.json`. A plain `claude` launch keeps the provider configured in that file and gets no address from this profile. Pass `--settings`, the address, and the key on every launch. `ANTHROPIC_API_KEY` works in place of `ANTHROPIC_AUTH_TOKEN`.

To skip typing the address and the key on each launch, choose one of these options:

**Alias.** Add the launch command to your shell's startup file as an alias:

```sh
alias claude-cairn='ANTHROPIC_BASE_URL="$CAIRN_URL" ANTHROPIC_AUTH_TOKEN="$CAIRN_API_KEY" claude --settings ~/.claude/cairn.json'
```

Run `claude-cairn` to start a session. The single quotes delay expansion until each launch, so the alias always uses the current key and address. `CAIRN_URL` and `CAIRN_API_KEY` must be set in every new shell. See [Export the API key](README.md#export-the-api-key). Arguments after the alias go to Claude Code, for example `claude-cairn --continue`.

**Values in the profile.** Add the address and the key to the profile's `env` block. Write both values in full. The profile does not expand variables:

```json
{
  "env": {
    "ANTHROPIC_BASE_URL": "<your-stack-address>",
    "ANTHROPIC_AUTH_TOKEN": "<your_key>"
  }
}
```

Then start Claude Code with `claude --settings ~/.claude/cairn.json`. The file now contains the key in plain text. Do not sync or commit it. Update the file when the key or the address changes.

Do not export `ANTHROPIC_BASE_URL` or `ANTHROPIC_AUTH_TOKEN` in your shell's startup file. Every plain `claude` session then uses the gateway, and the token replaces your Claude login.

Model IDs come from `GET /v1/models` ([Find available model ID](README.md#find-available-model-id)). Claude Code can request the model list from the gateway, but it filters the result. It keeps only entries whose ID contains `claude` or `anthropic` ([Model discovery](https://code.claude.com/docs/en/llm-gateway-protocol.md#model-discovery)). The open-weight model IDs of an OpenCairn recipe therefore never appear in the picker.

List these models in `modelPicker`, one row per model your key can use. `replaceBuiltInOptions: true` removes the Opus, Sonnet, and Haiku rows. Otherwise, these rows show the models that the aliases name. `modelPicker` needs Claude Code 2.1.242 or later.

## Match the context limit to the recipe

Claude Code does not know the model IDs the gateway reports. It assumes a context window of 1m tokens. It shows this message when the session starts:

```text
Claude Code doesn't recognize the model "local:openbmb/MiniCPM5-1B", so it assumes
a context window of 1m tokens.
```

Automatic compaction uses the assumed window. A long session can then exceed the model's real limit, and the gateway rejects the request. Set `CLAUDE_CODE_MAX_CONTEXT_TOKENS` to the deployment's context limit, as the profile above does. An ID without a `[1m]` suffix accepts this value directly ([Correct the window for a gateway or custom model ID](https://code.claude.com/docs/en/model-config#correct-the-window-for-a-gateway-or-custom-model-id)). To read the value, see [Find the context limit](README.md#find-the-context-limit).

To stop compaction on unknown model IDs, set `CLAUDE_CODE_DISABLE_UNKNOWN_MODEL_WINDOW_ENFORCEMENT=1`. Claude Code then waits for the gateway's too-long error instead.

## Trust the certificate (HTTPS, optional)

For a stack with HTTPS, follow [Trust the certificate](README.md#trust-the-certificate-https-optional) in the shared steps first. Claude Code runs on Node.js and reads `NODE_EXTRA_CA_CERTS` from the shell that starts it. To set the variable on every launch, add it to the launch command or the alias:

```sh
NODE_EXTRA_CA_CERTS="$HOME/.cairn/caddy-root.crt" ANTHROPIC_BASE_URL="$CAIRN_URL" ANTHROPIC_AUTH_TOKEN="$CAIRN_API_KEY" claude --settings ~/.claude/cairn.json
```

Do not set the variable in the profile. The profile does not expand `$HOME` or `~`, and a value in the profile overrides the one in your shell.

Claude Code prints a warning that names this variable when it cannot read the whole file. If you see the warning at startup, check the path and the file contents.

## After you deploy a different recipe

List the models again and read the new context limit. Then update the profile: the IDs in `env` and `modelPicker`, `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, and `CLAUDE_CODE_MAX_OUTPUT_TOKENS`. Start a new session; Claude Code reads the profile at startup.

## Troubleshooting

- **`Failed to authenticate. API Error: 403` naming `metadata.user_id`:** the key rejects requests that name a different user. Set **Mismatched `user` field** to **Always accept** on the key. An operator can allow this for all keys with `reject_user_mismatch: false` in the gateway configuration. Claude Code adds "Failed to authenticate" before every `403` error. Read the text after that prefix. An exhausted budget produces the same prefix.
- **A request fails although the budget is not exhausted:** for an unknown model, Claude Code requests up to 32k output tokens. The gateway uses this number to price the request. If your key has a small budget, lower the number. The profile sets `CLAUDE_CODE_MAX_OUTPUT_TOKENS` to `8192`.
- **`There's an issue with the selected model` on every request:** check that `ANTHROPIC_BASE_URL` does not end in `/v1`. Claude Code adds `/v1/messages`, so the request address contains `/v1` twice. The gateway returns `404`, and Claude Code shows this message in place of the error. Start a new session with `CAIRN_URL` set without the `/v1` suffix. Or remove `/v1` from the value in the profile.
- **`400` naming `context_management`:** Claude Code enables beta capabilities by default. The gateway rejects them with `context_management and betas require a provider with a native Anthropic Messages API`. Set `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS=1` in the profile to remove them.
- **`400` naming `System message must be at the beginning`:** Claude Code sends some reminder text as `role: "system"` entries inside `messages` for model IDs it does not recognize ([Gateway protocol](https://code.claude.com/docs/en/llm-gateway-protocol.md)). The gateway passes these entries to the model server. The model's chat template accepts a system message only at the start, so the model server rejects the request. No setting disables these entries, and `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` does not remove them. A fix needs a gateway change.
- **`400` with `invalid_model`:** the model ID has no provider prefix, or the prefix names no provider in the gateway configuration. List the models your key can use. Copy the ID exactly. The gateway checks only the prefix. A wrong model name after a valid prefix does not produce this error. The request goes to the deployed model.
- **The startup warning about a 1m context window:** this warning is expected for a gateway model ID. Set `CLAUDE_CODE_MAX_CONTEXT_TOKENS` to replace the assumed value. The warning then goes away.
- **A profile value has no effect:** Claude Code reads the file at startup. Start a new session. A value in the file overrides the same variable exported in your shell. To control the variable from the shell, remove it from the file.
- **A plain `claude` session uses your OpenCairn model by default:** `Enter` in `/model` saves the selection as your Claude Code default. `/model <id>` does the same. To switch models for the current session only, press `s` on a row. This does not change the default.
- **`self signed certificate in certificate chain` or another `CERT_` error:** Claude Code does not trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional).
- **The model answers but never calls tools:** the recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.
- **A request makes no progress and then fails while a model cold-starts:** on a gateway, Claude Code aborts a streamed response after a five-minute gap between chunks. Set `API_FORCE_IDLE_TIMEOUT=0` to disable this timeout. A stream watchdog can still end a long pause with no data.

For the variables a gateway deployment needs, see [Connect Claude Code to an LLM gateway](https://code.claude.com/docs/en/llm-gateway-connect.md), [Model configuration](https://code.claude.com/docs/en/model-config.md), and [Environment variables](https://code.claude.com/docs/en/env-vars.md). The gateway's own guide, [Claude Code](https://github.com/mozilla-ai/otari/blob/main/docs/claude-code.md), covers spend tags, budgets, and session traces in the dashboard.
