#!/usr/bin/env bash

set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd -P)
cd "$root"

source "$root/scripts/common.sh"
source "$root/components/model-gateways/otari/setup.sh"

check_dependencies

generate_grafana_notification_policy() {
  jq -n --args '
{
  "apiVersion": 1,
  "policies": [
    {
      "orgId": 1,
      "receiver": $ARGS.positional[0],
      "routes": (
        $ARGS.positional | map({receiver: ., continue: true})
      )
    }
  ]
}' "$@" >"$root/configs/grafana/provisioning/alerting/notification-policy.json"
}

## Save the original stdout, then redirect stdout to stderr
exec 3>&1
exec 1>&2

example="$root/.env.example"
out="$root/.env"

[[ -f "$example" ]] || { echo "The file $example does not exist." >&2; exit 1; }

## The file .env exists
if [[ -f "$out" ]]; then
  echo ""
  echo "WARNING: If the stack starts at the end of the script, existing OpenCairn stack will be removed and data will be lost."
  echo "$(basename "$out") detected. It will be moved to $(basename "$out").bak"
  read -srn 1 -p "Press any key to continue or Ctrl+C to stop"; echo
  if [[ -f "$out.bak" ]]; then
    echo "$(basename "$out").bak already exists. The script will stop. It will not replace the file."
    exit 1
  else
    mv -n "$out" "$out.bak"
  fi
fi

echo ""

## Use the file .env.bak as the source. If the file .env does not exist, use the example file.
source_env="$example"
[[ -f "$out.bak" ]] && source_env="$out.bak"

declare -A val=()

https_opt=false
google_sso_opt=false
smtp_opt=false

default_stack_domain=$(get_default_value STACK_DOMAIN)
default_stack_port=$(get_default_value STACK_PORT)
default_stack_port=${default_stack_port:-80}

echo "\
Press Enter to use the default value shown in brackets
For yes/no questions, the uppercase letter is the default answer"

print_section "Optional features"
echo "HTTPS encrypts client connections. Press Enter to use HTTP"
if confirm "Use HTTPS?"; then
  https_opt=true
  default_stack_domain=$(hostname)
  default_stack_port=443
fi

echo "Google SSO lets users sign in with their Google Workspace accounts"
if confirm "Use Google SSO?"; then
  google_sso_opt=true
  default_stack_domain=localhost
fi

echo "SMTP lets the stack send email, such as user invitations"
if confirm "Enable SMTP?"; then
  smtp_opt=true
  default_stack_domain=${default_stack_domain:-$(hostname)}
fi

print_section "Stack configuration"
echo "Clients use this domain name to connect to the stack"
if $https_opt || $google_sso_opt || $smtp_opt; then
  not_empty prompt_visible_default STACK_DOMAIN "$default_stack_domain"
else
  prompt_visible_default STACK_DOMAIN ""
fi
echo "Clients connect to the stack on this port"
not_empty prompt_visible_default STACK_PORT "$default_stack_port"
val[STACK_DOMAIN]="$STACK_DOMAIN"
val[STACK_PORT]="$STACK_PORT"

if $https_opt; then
  print_section "HTTPS configuration"
  URI_SCHEME=https
  CADDY_TLS="tls internal"
  echo "Without a TLS certificate and private key, a local CA issues a certificate for HTTPS. By default, clients do not trust this CA."
  if confirm "Use your own TLS certificate and private key?"; then
    TLS_CERTS_DIR=$(get_default_value TLS_CERTS_DIR)
    TLS_CERT=$(get_default_value TLS_CERT)
    TLS_KEY=$(get_default_value TLS_KEY)
    mkdir -p "$root/$TLS_CERTS_DIR"
    echo "Before you start the stack, provide '$TLS_CERT' and '$TLS_KEY' in '$(realpath "$root/$TLS_CERTS_DIR")'"
    read -srn 1 -p "Press any key to continue"; echo
    CADDY_TLS="tls /tls_certs/${TLS_CERT} /tls_certs/${TLS_KEY}"
  fi
  val[URI_SCHEME]="$URI_SCHEME"
  val[CADDY_TLS]="$CADDY_TLS"
  val[REVERSE_PROXY_CONTAINER_PORT]=443
fi

if $smtp_opt; then
  print_section "SMTP configuration"
  if [[ "$STACK_DOMAIN" == ?*.?* ]]; then
    sender_domain="$STACK_DOMAIN"
  else
    sender_domain="$STACK_DOMAIN.internal"
  fi
  echo "Set the domain in the sender address: noreply@${sender_domain}"
  not_empty prompt_visible_default SMTP_SENDER_DOMAIN "${sender_domain}"
  echo "Without an external mail relay, mail delivery is best effort. Recipients can reject it or mark it as spam."
  if confirm "Use an external mail relay?"; then
    echo "The hostname of the mail relay"
    not_empty prompt_visible_default SMTP_HOST
    echo "The port that the mail relay listens on"
    not_empty prompt_visible_default SMTP_PORT
    echo "The relay username. Leave empty to connect without a username."
    prompt_visible_default SMTP_USER ""
    echo "The relay password. Leave empty to connect without a password."
    prompt_secret_default SMTP_PASSWORD ""
    val[SMTP_HOST]="$SMTP_HOST"
    val[SMTP_PORT]="$SMTP_PORT"
    val[SMTP_USER]="$SMTP_USER"
    val[SMTP_PASSWORD]="$SMTP_PASSWORD"
    val[SMTP_TLS_SECURITY_LEVEL]="secure"
    if [[ "$SMTP_PORT" == 465 ]]; then
      val[SMTP_TLS_WRAPPERMODE]="yes"
    fi
  fi
  val[SMTP_SENDER_DOMAIN]="$SMTP_SENDER_DOMAIN"
  val[COMPOSE_PROFILES]=smtp-relay
fi

if $google_sso_opt; then
  print_section "Google SSO"
  echo "The OAuth client ID from Google Cloud"
  not_empty prompt_visible_default AUTH_GOOGLE_CLIENT_ID
  echo "The secret for that OAuth client"
  not_empty prompt_secret_default AUTH_GOOGLE_CLIENT_SECRET
  echo "The Google Workspace domain for sign-in"
  not_empty prompt_visible_default AUTH_GOOGLE_HOSTED_DOMAIN
  echo "Set which Google groups can sign in to Grafana. Leave empty to allow any group."
  prompt_visible_default AUTH_GOOGLE_ALLOWED_GROUPS ""
  val[AUTH_GOOGLE_ENABLED]=true
  val[AUTH_GOOGLE_CLIENT_ID]="$AUTH_GOOGLE_CLIENT_ID"
  val[AUTH_GOOGLE_CLIENT_SECRET]="$AUTH_GOOGLE_CLIENT_SECRET"
  val[AUTH_GOOGLE_HOSTED_DOMAIN]="$AUTH_GOOGLE_HOSTED_DOMAIN"
  val[AUTH_GOOGLE_ALLOWED_GROUPS]="$AUTH_GOOGLE_ALLOWED_GROUPS"
fi

print_section "Observability platform configuration"
echo "The password for the administrator account"
prompt_password_default GF_SECURITY_ADMIN_PASSWORD
val[GF_SECURITY_ADMIN_PASSWORD]="$GF_SECURITY_ADMIN_PASSWORD"
val[GF_SECURITY_SECRET_KEY]=$(get_default_value GF_SECURITY_SECRET_KEY || openssl rand -hex 32)
## Configure Grafana alert notifications
gf_contact_points=()
if confirm "Send alerts to Slack?"; then
  echo "The Slack webhook URL. Leave empty to disable Slack alerts."
  prompt_visible_default SLACK_WEBHOOK_URL ""
  val[SLACK_WEBHOOK_URL]="$SLACK_WEBHOOK_URL"
  [[ -z "$SLACK_WEBHOOK_URL" ]] || gf_contact_points+=("default-slack")
fi
echo "Provisioned contact points are not modifiable. If necessary, create new contact points."
if $smtp_opt && confirm "Provision the email contact point to send email alerts?"; then
  echo "The alert recipients. Leave empty to disable email alerts."
  prompt_visible_default ALERT_TO_EMAIL_ADDRESSES ""
  val[ALERT_TO_EMAIL_ADDRESSES]="$ALERT_TO_EMAIL_ADDRESSES"
  [[ -z "$ALERT_TO_EMAIL_ADDRESSES" ]] || gf_contact_points+=("default-email")
fi
if [[ ${#gf_contact_points[@]} -eq 0 ]]; then
  gf_contact_points+=("empty")
fi
generate_grafana_notification_policy "${gf_contact_points[@]}"

## Configure DCGM exporter
if check_hardware_target nvidia 2>&1 && confirm "Collect NVIDIA GPU metrics with DCGM Exporter?"; then
  echo "Press Enter to use the DCGM exporter that is part of the stack"
  if confirm "Use the DCGM exporter on the host?"; then
    val[DCGM_EXPORTER_REPLICAS]=0
  fi
  echo "The port for the DCGM exporter"
  not_empty prompt_visible_default DCGM_EXPORTER_PORT
  val[DCGM_EXPORTER_PORT]="$DCGM_EXPORTER_PORT"
else
  val[OTELCOL_DCGM_METRICS_RECEIVER]=
  val[DCGM_EXPORTER_REPLICAS]=0
fi

## Configure Node exporter
if confirm "Collect host metrics with Node Exporter?"; then
  echo "Press Enter to use the Node exporter that is part of the stack"
  if confirm "Use the Node exporter on the host?"; then
    val[NODE_EXPORTER_REPLICAS]=0
  fi
  echo "The port for the Node Exporter"
  not_empty prompt_visible_default NODE_EXPORTER_PORT
  val[NODE_EXPORTER_PORT]="$NODE_EXPORTER_PORT"
else
  val[OTELCOL_NODE_METRICS_RECEIVER]=
  val[NODE_EXPORTER_REPLICAS]=0
fi

print_section "Model gateway configuration"
echo "Wait for the system to configure the model gateway..."
model_gateway_env_setup

print_section "Model server configuration"
echo "A Hugging Face token can increase model download limits"
prompt_secret_default HF_TOKEN ""
val[HF_TOKEN]="$HF_TOKEN"
val[MODEL_SERVER_API_KEY]=$(get_default_value MODEL_SERVER_API_KEY || echo "sk-$(openssl rand -hex 32)")

write_env "$example"
source_env="$out"

"$root/model-selection.sh" --no-start

print_section "End of configuration"

if [[ -f "$out.bak" ]] && command -v git 1>/dev/null 2>&1 && ! git diff --no-index --quiet "$out.bak" "$out" && echo "Changes can include passwords and tokens" && confirm "Show the changes to $(basename "$out")?"; then
  git diff --no-index --ignore-blank-lines --ignore-space-change "$out.bak" "$out" 2>/dev/null || true
  echo ""
fi

URI_SCHEME=$(get_deploy_value URI_SCHEME)
STACK_DOMAIN=$(get_deploy_value STACK_DOMAIN)
STACK_DOMAIN="${STACK_DOMAIN:-localhost}"
STACK_PORT=$(get_deploy_value STACK_PORT)
url="$URI_SCHEME://$STACK_DOMAIN:$STACK_PORT"

if $google_sso_opt; then
  echo "\
In https://console.cloud.google.com/auth/clients, add these URIs under Authorized redirect URIs:
  Model gateway: $url/auth/google/callback
  Grafana: $url/grafana/login/google"
  echo ""
fi

echo "Downloading container images and model files can take several minutes"
if check_stack_deployed; then
  echo "WARNING: Existing OpenCairn stack will be removed and data will be lost"
fi
return_code=1
if confirm "Start the OpenCairn stack?"; then
  return_code=0
  docker compose down -v && docker compose up -d --wait || return_code=$?
  if [[ "$return_code" != "0" ]]; then
    echo "\
Failed to start the OpenCairn stack. To check the docker logs:
  docker compose logs"
  fi

  if check_service_status model-gateway >/dev/null; then
    model_gateway_set_metadata "$URI_SCHEME" "$STACK_DOMAIN:$STACK_PORT" || true
    check_model_gateway_status "$URI_SCHEME" "$STACK_DOMAIN:$STACK_PORT" "$(get_deploy_value MODEL_PUBLISHER)/$(get_deploy_value MODEL_NAME)" >/dev/null || model_gateway_status=Unhealthy
    model_gateway_status="${model_gateway_status:-Healthy}"
  fi
  model_gateway_status="${model_gateway_status:-Unhealthy}"

  if check_service_status observability-stack >/dev/null; then
    observability_status=Healthy
  fi
  observability_status="${observability_status:-Unhealthy}"
fi
echo "##########"
echo ""

if [[ "$return_code" != "0" ]]; then
  echo "\
To start the stack manually:
  docker compose down -v && docker compose up -d --wait"
  echo ""
fi

## Restore stdout and close the saved descriptor
exec 1>&3
exec 3>&-

print_model_gateway_status "$url" "${model_gateway_status:--}"
echo ""

echo "\
# Observability
  URL: $url/grafana
  User: $(get_deploy_value GF_SECURITY_ADMIN_USER)
  Password: $(unwrap_quote "$GF_SECURITY_ADMIN_PASSWORD")
  Status: ${observability_status:--}"

exit ${return_code:-0}
