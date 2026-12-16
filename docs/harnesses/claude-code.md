# Claude Code

Before you start, complete the [shared steps](README.md#before-you-start) and [install Claude Code](https://code.claude.com/docs/en/setup). Run `claude --version` to check that it's installed. You need Claude Code 2.1.242 or later.

## Point Claude Code at the gateway

Claude Code sends requests in the Anthropic Messages format. The model gateway serves this format at `/v1/messages`. The setup needs one profile file.

1. In the gateway dashboard, open **API keys** ([`http://localhost:80/keys`](http://localhost:80/keys)), edit your key, and set **When a request names a different user** to **Always accept**. Otherwise every request fails with `403`, because Claude Code sends its own user ID. Spend still counts toward the key's owner.

2. Save this profile at `~/.claude/cairn.json`. Replace the address with your `CAIRN_URL`, and the model ID and context limit with the values from [Find the model ID and context limit](README.md#find-the-model-id-and-context-limit).

   ```json
   {
     "apiKeyHelper": "printf '%s' \"$CAIRN_API_KEY\"",
     "env": {
       "ANTHROPIC_BASE_URL": "http://localhost:80",
       "ANTHROPIC_MODEL": "openbmb/minicpm5-1b",
       "ANTHROPIC_DEFAULT_OPUS_MODEL": "openbmb/minicpm5-1b",
       "ANTHROPIC_DEFAULT_SONNET_MODEL": "openbmb/minicpm5-1b",
       "ANTHROPIC_DEFAULT_HAIKU_MODEL": "openbmb/minicpm5-1b",
       "CLAUDE_CODE_MAX_CONTEXT_TOKENS": "65536",
       "CLAUDE_CODE_MAX_OUTPUT_TOKENS": "8192",
       "CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS": "1"
     },
     "modelPicker": {
       "replaceBuiltInOptions": true,
       "options": [
         { "model": "openbmb/minicpm5-1b", "label": "MiniCPM5 1B" }
       ]
     }
   }
   ```

   | Setting | What it does |
   |---|---|
   | `apiKeyHelper` | Command that gives Claude Code your key. It reads `CAIRN_API_KEY` from your shell at each launch, so the file holds no key. |
   | `ANTHROPIC_BASE_URL` | The gateway address, without `/v1`. Write it in full: Claude Code doesn't read variables here. |
   | `ANTHROPIC_MODEL` | Model for the main conversation. |
   | `ANTHROPIC_DEFAULT_OPUS_MODEL`, `_SONNET_MODEL`, `_HAIKU_MODEL` | Model used when Claude Code asks for a tier. Background calls use Haiku; subagents use the tier they're assigned. Point all three at your model. |
   | `CLAUDE_CODE_MAX_CONTEXT_TOKENS` | Your model's `context_window`. |
   | `CLAUDE_CODE_MAX_OUTPUT_TOKENS` | Caps the answer length. You choose it: keep it well below `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, so the prompt has room. Claude Code asks for up to 32k output tokens for models it doesn't recognize. |
   | `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` | Stops Claude Code from sending pre-release `anthropic-beta` headers and fields. The model server doesn't use them. |
   | `modelPicker` | Puts your model in the `/model` menu. Claude Code only lists gateway models whose ID contains `claude` or `anthropic` ([Model discovery](https://code.claude.com/docs/en/llm-gateway-protocol#model-discovery)), so yours won't show up without this. `replaceBuiltInOptions: true` removes the Opus, Sonnet, and Haiku rows. |

   After you deploy a different recipe, update the model IDs in `env` and `modelPicker`, `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, and `CLAUDE_CODE_MAX_OUTPUT_TOKENS`, then start a new session.

3. Start Claude Code with the profile, in a shell where `CAIRN_API_KEY` is exported:

   ```sh
   claude --settings ~/.claude/cairn.json
   ```

4. Check the setup. In the session, run `/status`: **Auth token** should show `apiKeyHelper`, **Anthropic base URL** your address, and **Model** your model ID, such as `openbmb/minicpm5-1b`. Then run `/model`: the picker should show your model, below the Default row. Press `Esc` to close it. Then send `Reply with exactly: gateway-ok`. A reply means Claude Code reaches the gateway.

   On a CPU recipe, a full session can take longer than the gateway's 10-minute limit to answer, because Claude Code sends a long prompt with every request. For a quick check of the connection, start a session with a short prompt and no tools:

   ```sh
   claude --settings ~/.claude/cairn.json --tools "" --system-prompt "You are terse."
   ```

## Trust the certificate (HTTPS, optional)

If you did [Trust the certificate](README.md#trust-the-certificate-https-optional), set this before you launch Claude Code:

```sh
export NODE_EXTRA_CA_CERTS="$HOME/.cairn/caddy-root.crt"
```

To keep it for every launch, add the line to your shell's startup file, such as `~/.bashrc`.

## Troubleshooting

### Requests fail

#### `Failed to authenticate. API Error: 403 'metadata.user_id' does not match the authenticated API key's user`

Do step 1 of [Point Claude Code at the gateway](#point-claude-code-at-the-gateway). An operator can allow this for all keys with `reject_user_mismatch: false` in the gateway configuration.

#### `Failed to authenticate. API Error: 403 User '…' has exceeded token limit`

The key is valid, but its owner reached a token limit set in the dashboard. Dollar budgets don't apply: the local model costs nothing. Before a request runs, the gateway counts the output tokens it asks for against the token limit. Claude Code asks for up to 32k for models it doesn't recognize, so a small token limit can refuse a request before the limit is reached. Lower `CLAUDE_CODE_MAX_OUTPUT_TOKENS` in the profile, or raise the limit.

#### `401 Invalid API key · retrying…`

`CAIRN_API_KEY` is wrong or out of date. Press `Esc`, export the right key, and start a new session. With `claude -p`, Claude Code retries without printing this error.

#### `apiKeyHelper failed: did not return a value`

`CAIRN_API_KEY` isn't set in the shell that started Claude Code. Export it, then start a new session.

#### `There's an issue with the selected model (…). It may not exist or you may not have access to it.`

The gateway returned `404`, and Claude Code shows this message instead. Two causes:

- `ANTHROPIC_BASE_URL` ends in `/v1`. Claude Code adds `/v1/messages`, so the address contains `/v1` twice. Remove `/v1` from the address in the profile, then start a new session.
- The model ID doesn't exist. Copy it exactly as `/v1/models` lists it.

#### `API Error: 400 Unknown or unsupported model '…'`

The gateway doesn't know the model ID. Copy it exactly as `/v1/models` lists it.

#### `self signed certificate in certificate chain` or another `CERT_` error

Claude Code doesn't trust the certificate authority of your HTTPS stack. See [Trust the certificate](#trust-the-certificate-https-optional). If Claude Code prints a warning naming `NODE_EXTRA_CA_CERTS` at startup, it couldn't read the file: check the path and the file contents.

### Settings don't take effect

#### `API Error: Invalid URL`

The profile contains `$CAIRN_URL` or another variable in `env`. Claude Code doesn't read variables there. Write the address in full.

#### A changed profile value has no effect

Claude Code reads the profile at startup, so start a new session. A value in the profile overrides the same variable exported in your shell. To control the variable from the shell, remove it from the profile.

#### A plain `claude` session uses your gateway model

Pressing `Enter` in `/model`, or running `/model <id>`, saves the model as your default: Claude Code writes `"model"` to `~/.claude/settings.json`. In a plain `claude` session, run `/model` and pick another model, or remove the `"model"` line. To switch models for the current session only, press `s` on a row in `/model`.

### During a session

#### `Model "…" isn't recognized · context assumed to be 1m tokens`

With `claude -p`, the same warning reads `Claude Code doesn't recognize the model "…", so it assumes a context window of 1m tokens`. Set `CLAUDE_CODE_MAX_CONTEXT_TOKENS` to your model's `context_window`; the warning then goes away. This works for an ID without a `[1m]` suffix ([Correct the window for a gateway or custom model ID](https://code.claude.com/docs/en/model-config#correct-the-window-for-a-gateway-or-custom-model-id)).

#### No reply, then `The upstream provider stopped responding before completing the message`

The model server is too slow for Claude Code. Claude Code's first request holds about 22,000 tokens of instructions and tool definitions. On the CPU recipe, the model can't read them within the gateway's 10-minute limit. Claude Code then retries, and `Esc` doesn't stop its background requests, which also carry your message. To free the model for everyone using the stack, quit Claude Code, then wait a few minutes for the model to finish its current step, or restart the model server. For regular use, deploy a GPU recipe.

#### The model answers but never calls tools

The recipe must enable tool calls in the model server. Check `model-server-config.yaml` in the deployed recipe for a tool-call parser.

## More information

- Claude Code docs: [Connect Claude Code to an LLM gateway](https://code.claude.com/docs/en/llm-gateway-connect), [Model configuration](https://code.claude.com/docs/en/model-config), and [Environment variables](https://code.claude.com/docs/en/env-vars).
- The gateway's [Claude Code guide](https://github.com/mozilla-ai/otari/blob/main/docs/claude-code.md) covers spend tags, budgets, session traces, workspace MCP servers, and importing past sessions.
