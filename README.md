![OpenCairn Preview Release, a Mozilla × Mila research collaboration](.github/assets/opencairn-preview-banner.jpg)

# OpenCairn

The sovereign, open source AI stack.

As AI moves from a productivity tool into how your organization operates, you need to control, govern, and assess it. The open source components exist, but assembling them is hard. OpenCairn integrates model serving, a gateway, observability, and security from open source components, and maintains them as one.

OpenCairn is a research collaboration between [Mozilla](https://mozilla.org) and [Mila](https://mila.quebec).

> [!NOTE]
> **Preview**: This is a preview release of the stack limited to single-node deployments with only a few model recipes. Expect breaking changes as new releases get published.

## Where to start

**Want to try the stack?** OpenCairn comes with recipes that run on CPU, so you don't need a GPU to get started. Follow [Quick start](#quick-start), then [Connect your tools](#connect-your-tools).

## Requirements

- A Linux host.
- `bash>=4.3`.
- `curl`, `openssl`, `jq` and [`yq`](https://github.com/mikefarah/yq).
- Docker Engine and Docker Compose. Preview tested with Docker Engine 29.2.1 and Docker Compose 5.0.2.
- For NVIDIA GPUs: the NVIDIA driver and the NVIDIA Container Toolkit.
- Enough disk space for the container images and the model weights.
- *Optional*: a Hugging Face token for faster downloads.

## Quick start

1. Clone the repository and go to its root directory.

   ```sh
   git clone https://github.com/opencairn-ai/opencairn-stack.git && cd opencairn-stack
   ```

2. Run the setup script.

   ```sh
   ./setup.sh
   ```

   Follow the prompts to configure the stack and select a model recipe. Setup saves your choices in `.env` and asks whether to start the stack. To change the model later, run `./model-selection.sh`.

   > **Note**: A recipe serves one model with one model server on one type of hardware. Each recipe is a folder at `recipes/<HARDWARE_TARGET>/<MODEL_NAME>/<MODEL_PUBLISHER>/<MODEL_SERVER>/`. See [`recipes/README.md`](recipes/README.md).

   The first launch downloads the container images and the model weights. This step can take a while. Adding a `HF_TOKEN` to `.env` speeds up the model download.

### Enable HTTPS (optional)

The stack uses HTTP by default. To enable HTTPS, run `./setup.sh`. Select HTTPS, then enter a hostname and port.

**Bring your own certificate.** In setup, select the option to use your own TLS certificate and private key. Before you start the stack, put the PEM certificate and its intermediate certificates in `./secrets/tls/certificate.crt.pem`. Put the matching private key in `./secrets/tls/private.key.pem`.

The stack does not automatically obtain or renew public certificates. To renew, replace the files at the same paths and reload the reverse proxy configuration:

```sh
docker compose exec reverse-proxy caddy reload --config /etc/caddy/Caddyfile --force
```

**Use a self-signed certificate.** If you do not give setup a certificate, the stack issues a self-signed certificate from its own local CA.

> [!WARNING]
> A self-signed certificate is for local tests on a machine you control. Send the certificate only over a trusted channel. If more than one person uses the stack, or the stack stays up after the test, use a certificate from your organization's certificate authority.

Copy the root certificate:

```sh
docker compose cp reverse-proxy:/data/caddy/pki/authorities/local/root.crt caddy-root.crt
```

Import `caddy-root.crt` into the trust store your browser uses. Then follow [Trust the certificate](docs/harnesses/README.md#trust-the-certificate-https-optional) to make your harness trust it.

### Enable Google SSO (optional)

1. Follow the [Grafana Google OAuth guide](https://grafana.com/docs/grafana/latest/setup-grafana/configure-access/configure-authentication/google/#configure-google-oauth-authentication) to create one Google OAuth web client.
2. Run `./setup.sh`. Select HTTPS if you use a domain other than `localhost`. Answer **yes** to **Use Google SSO?** Enter the client ID, client secret, and Google Workspace domain. Leave the allowed groups field blank unless you want to restrict Grafana access by group.
3. Complete setup. In [Google Auth Platform](https://console.cloud.google.com/auth/clients), open your OAuth client. Add both URLs printed by setup to the **Authorized redirect URIs** field.

Grafana uses the Workspace domain and any allowed groups to control access. The model gateway accepts existing or invited users. Public signup stays off.

### Set up the SMTP relay (optional)

1. In `./setup.sh`, answer **yes** to **Enable SMTP?** Enter the sender domain when prompted. For example, use `example.org` to send mail from `noreply@example.org`.
2. To send mail through your provider, answer **yes** to **Use an external mail relay?** Enter the relay hostname and port. Enter a username and password if your provider requires them. If you answer **no**, the stack tries to deliver mail directly to each recipient’s mail server.

## Connect your tools

Any tool that connects to an OpenAI-compatible or Anthropic-compatible API can use the stack.

### Test the stack

1. Open the model gateway dashboard at [`http://localhost:80/`](http://localhost:80/).
2. Sign in with your `OTARI_MASTER_KEY`. It is in `.env`, and setup also prints it.
3. Open the **Playground** ([`http://localhost:80/playground`](http://localhost:80/playground)) and send a message to the model.

### Get an API key

In the same dashboard, go to **API keys** ([`http://localhost:80/keys`](http://localhost:80/keys)), create a new key, and copy it.

### Configure your tools

1. **Find your model ID.** List the models your key can use (requires `jq`):

   ```sh
   curl -s -H "Authorization: Bearer <your_key>" http://localhost:80/v1/models | jq -r '.data[].id'
   ```

   Use an ID exactly as it's printed, for example `openbmb/minicpm5-1b`. The list changes when you deploy a different recipe.

2. Point your tool at the gateway. Choose the format your tool supports:

   | If your tool uses…       | Set the base URL to      | Notes                        |
   | ------------------------ | ------------------------ | ---------------------------- |
   | OpenAI-compatible API    | `http://localhost:80/v1` | Include `/v1`                |
   | Anthropic-compatible API | `http://localhost:80`    | No `/v1`; the client adds it |

3. Enter your key in the tool's API key setting.

Follow the setup page for your harness in [`docs/harnesses/`](docs/harnesses/).

## Monitor the stack

Open [`http://localhost:80/grafana`](http://localhost:80/grafana) and sign in as `admin` with your `GF_SECURITY_ADMIN_PASSWORD`. The stack comes provisioned with tailored dashboards found under `Dashboards`.

| Dashboard              | Description                                                |
| ---------------------- | ---------------------------------------------------------- |
| **Overview**           | Home dashboard: stack health, model access, request and token rates, and hardware metrics |
| **Status**             | Current health and uptime for each service                 |
| **Metrics**            | Throughput, latency (TTFT, ITL, TPOT, E2E), KV cache usage |
| **Traces**             | Recent requests, broken down by step                       |
| **Logs**               | Logs from every service, filtered by service               |
| **Node Exporter Full** | Host CPU, memory, disk and network                         |
| **NVIDIA DCGM**        | GPU usage, memory, temperature and power (NVIDIA only)     |

### Send alerts to Slack (optional)

1. Follow [Grafana’s webhook instructions](https://grafana.com/docs/grafana/latest/alerting/configure-notifications/manage-contact-points/integrations/configure-slack/#webhook-url) to create an incoming webhook for the Slack channel that should receive alerts. Copy the webhook URL.
2. In `./setup.sh`, answer **yes** to **Send alerts to Slack?** Paste the URL at the `SLACK_WEBHOOK_URL` prompt.

### Send alerts by email (optional)

1. [Set up the SMTP relay](#set-up-the-smtp-relay-optional) in `./setup.sh`. The email alert prompt appears only when SMTP is enabled.
2. In the same setup run, answer **yes** to **Provision the email contact point to send email alerts?** Enter the recipient addresses at the `ALERT_TO_EMAIL_ADDRESSES` prompt. Use a comma between addresses. See [Grafana’s email settings](https://grafana.com/docs/grafana/latest/alerting/configure-notifications/manage-contact-points/integrations/configure-email/#email-settings) for details.

## Report a bug

- For a bug in OpenCairn setup or integration, [open a public bug report](https://github.com/opencairn-ai/opencairn-stack/issues/new?template=bug_report.md).
- For a suspected vulnerability, follow the [private reporting instructions](SECURITY.md).

## License

OpenCairn is licensed under the [Apache License 2.0](LICENSE).

The stack pulls container images and model weights from third parties. OpenCairn does not distribute them, and their own licenses apply. See [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md). Before you deploy a model, read its license on the model card.
