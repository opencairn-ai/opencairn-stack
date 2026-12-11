# Harnesses

Do the shared steps below first. Then follow the setup page for your harness.

## Table of contents

1. [Before you start](#before-you-start)
1. [Export the API key](#export-the-api-key)
1. [Trust the certificate (HTTPS, optional)](#trust-the-certificate-https-optional)
1. [Find available model ID](#find-available-model-id)
1. [Find the context limit](#find-the-context-limit)
1. [Set up your harness](#set-up-your-harness)

## Before you start

1. Start the stack. See [Quick start](../../README.md#quick-start).
1. Create a key. See [Get an API key](../../README.md#get-an-api-key).
1. Export the stack's address. Every command and setup page here reads this variable:

   ```sh
   export CAIRN_URL="<your-stack-address>"
   ```

   Use the `URL:` value that `./setup.sh` prints under `# Model Gateway`, for example `http://localhost:80`. Do not add a trailing `/` or the API prefix. The setup pages add `/v1` or `/api/v1` themselves. Add the export to your shell's startup file to keep the variable across shells. Some harness configuration files cannot read variables. Those files keep the placeholder `<your-stack-address>`, and the setup page for that harness tells you where to put the real value.

Most coding harnesses need a model that supports tool calls. Confirm that your model supports tool calls. Check the model server flags in your deployment recipe.

## Export the API key

Every harness reads your key from the `CAIRN_API_KEY` variable. Choose how long the variable stays set:

**Current shell only.** The shell clears the variable when it exits. Use this for a one-time test.

```sh
export CAIRN_API_KEY="<your_key>"
```

**Every new shell.** Add the export to your shell's startup file. Then reload the file.

```sh
echo 'export CAIRN_API_KEY="<your_key>"' >> ~/.bashrc && source ~/.bashrc
```

**One launch only.** Put the assignment in front of the launch command instead of exporting it. The key then lives in that command's environment and not in your shell. Each setup page names its launch command.

## Trust the certificate (HTTPS, optional)

> [!WARNING]
> A self-signed certificate is for local tests on a machine you control. A client that trusts this root certificate trusts every server name the CA signs for. The CA's private key stays in a container volume on the stack host. Send the certificate only over a trusted channel. Do not put it on shared machines. If more than one person uses the stack, or the stack stays up after the test, use a certificate from your organization's certificate authority.

Skip this step if the stack uses plain HTTP only or uses a certificate from a public certificate authority. Do this step for a self-signed certificate or a certificate from a private certificate authority, such as your organization's.

A stack that uses a self-signed certificate needs the CA's root certificate on the client. Copy the certificate with the command in [Enable HTTPS](../../README.md#enable-https-optional). Store it in a permanent location:

```sh
mkdir -p ~/.cairn && mv caddy-root.crt ~/.cairn/caddy-root.crt
```

Then point your harness at the file. Node-based harnesses read the `NODE_EXTRA_CA_CERTS` variable:

```sh
export NODE_EXTRA_CA_CERTS="$HOME/.cairn/caddy-root.crt"
```

You can point the same variable at the root certificate of any certificate authority that issued your gateway's certificate. The variable applies only to processes that start with it. Codex is not Node-based. It reads `CODEX_CA_CERTIFICATE` instead. curl reads neither variable. For a stack with HTTPS, add `--cacert ~/.cairn/caddy-root.crt` to each curl command on this page. Each setup page shows how the certificate reaches that harness.

## Find available model ID

Model IDs change with the deployed recipe. Prefer a harness setup that reads models from the gateway at startup. Run this command to list the models your key can use:

```sh
curl -H "Authorization: Bearer $CAIRN_API_KEY" "$CAIRN_URL/v1/models"
```

Model IDs have the form `<PROVIDER>:<MODEL_PUBLISHER>/<MODEL_NAME>`, for example `local:openbmb/MiniCPM5-1B`.

`local` is the provider alias for the local model server. Copy the full ID, including this prefix.

## Find the context limit

The context limit is the number of tokens the model server accepts in one request. Set it on your harness. Automatic compaction then runs before the request grows past the limit.

Ask the gateway. `GET /v1/models` reports `context_window` for each model. For a model a local `vllm` or `sglang` server lists, this is the length that server runs the model at, so it is the value to use. Start from the command in [Find available model ID](#find-available-model-id). The `jq` filter keeps only the model IDs and their limits:

```sh
curl -s -H "Authorization: Bearer $CAIRN_API_KEY" "$CAIRN_URL/v1/models" | jq '.data[] | {id, context_window}'
```

Set the limit on the harness even when the gateway reports it. The setup page for your harness names the setting and the numbers it assumes. See [Set up your harness](#set-up-your-harness).

The limit changes with the recipe. Read it again after each deployment, along with the model IDs. See [Find available model ID](#find-available-model-id).

## Set up your harness

Follow the setup page for your harness:

- [Claude Code](claude-code.md)
- [Codex](codex.md)
- [OpenCode](opencode.md)
- [Pi](pi.md)
