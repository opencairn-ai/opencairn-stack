# Harnesses

## Before you start

1. Start the stack. See [Quick start](../../README.md#quick-start).
2. Create a key. See [Get an API key](../../README.md#get-an-api-key).
3. Export the stack's address and your key. Every setup page reads these two variables:

   ```sh
   export CAIRN_URL="http://localhost:80"
   export CAIRN_API_KEY="<your_key>"
   ```

   To keep them in new shells, add both lines to your shell's startup file, such as `~/.bashrc`. The file then holds the key in plain text; keep it private.

## Trust the certificate (HTTPS, optional)

Skip this step if the stack uses plain HTTP or a certificate from a public certificate authority.

Otherwise, your tools need the root certificate of the CA that signed the gateway's certificate:

- **Self-signed:** copy `caddy-root.crt` with the command in [Enable HTTPS](../../README.md#enable-https-optional).
- **Private CA, such as your organization's:** use that CA's root certificate.

Store it in a permanent location:

```sh
mkdir -p ~/.cairn && mv caddy-root.crt ~/.cairn/caddy-root.crt
```

For curl, add `--cacert ~/.cairn/caddy-root.crt` to each command on this page. Each setup page shows how to make that harness trust the certificate.

## Find the model ID and context limit

Your harness needs both values. List them for each model your key can use:

```sh
curl -s -H "Authorization: Bearer $CAIRN_API_KEY" "$CAIRN_URL/v1/models" | jq '.data[] | {id, context_window}'
```

- **`id`:** use it exactly as listed, for example `openbmb/minicpm5-1b`. The gateway then picks the provider. The stack configures one provider, `local`, its own model server. If you add another provider that serves the same model, pin requests with `local:openbmb/minicpm5-1b` where your harness lets you type the ID.
- **`context_window`:** the number of tokens the model server accepts in one request. Set it on your harness so the harness can shorten the conversation before it reaches the limit.

You can also browse them in the dashboard under **Models** ([`http://localhost:80/models`](http://localhost:80/models)). A model's page shows its limits.

Both values change with the deployed recipe, so check them again after each deployment.

## Set up your harness

Follow the setup page for your harness:

- [Claude Code](claude-code.md)
- [Codex](codex.md)
- [OpenCode](opencode.md)
- [Pi](pi.md)

For another harness, use the address, key, model ID, and context limit from the steps above with its OpenAI-compatible or Anthropic-compatible provider setting.
