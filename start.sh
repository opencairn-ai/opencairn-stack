#!/usr/bin/env bash

set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd -P)
cd "$root"

source "$root/scripts/common.sh"
source "$root/components/model-gateways/otari/setup.sh"

print_model_server_status() {
  local status="$1"
  echo "\
# Model Server
  Status: $status"
}

## Save the original stdout, then redirect stdout to stderr
exec 3>&1
exec 1>&2

_start_stack=true
_start_model_server=false

while [[ $# -gt 0 ]]
do
  _arg="$1"; shift
  case "${_arg}" in
    --model-server)
      _start_stack=false
      _start_model_server=true
    ;;
    -h | --help | *)
    if [[ "${_arg}" != "-h" ]] && [[ "${_arg}" != "--help" ]]
    then
      echo "Unknown option [${_arg}]"
    fi
    echo "Usage: $(basename "$0") [OPTION]"
    echo "--model-server "
    exit 1
    ;;
  esac
done

example="$root/.env.example"
out="$root/.env"

[[ -f "$out" ]] || { echo "The file $(basename "$out") does not exist. Run ./setup.sh first."; exit 1; }

## Use the file .env as the source.
source_env="$out"

URI_SCHEME=$(get_deploy_value URI_SCHEME)
STACK_DOMAIN=$(get_deploy_value STACK_DOMAIN)
STACK_DOMAIN="${STACK_DOMAIN:-localhost}"
STACK_PORT=$(get_deploy_value STACK_PORT)
url="$URI_SCHEME://$STACK_DOMAIN:$STACK_PORT"

echo "Downloading container images and model files can take several minutes"

if $_start_stack && check_stack_deployed; then
  echo "WARNING: Existing OpenCairn stack will be removed and data will be lost"
fi

if $_start_stack && confirm "Start the OpenCairn stack?"; then
  docker compose pull --policy missing
  return_code=0
  docker compose down -v && docker compose up -d --wait || return_code=$?
  if [[ "$return_code" != "0" ]]; then
    echo "\
Failed to start the OpenCairn stack. To check the docker logs:
  docker compose logs"
  fi
elif $_start_model_server && confirm "Start the model server?"; then
  docker compose pull --policy missing model-server
  return_code=0
  docker compose up -d --force-recreate --wait model-server || return_code=$?
  if [[ "$return_code" != "0" ]]; then
    echo "\
Failed to start the model server. To check the docker logs:
  docker compose logs model-server"
  fi
  observability_status="-"
fi

if [[ "${return_code:-1}" != "0" ]]; then
  model_gateway_status="-"
  model_server_status="-"
  observability_status="-"
fi

if [[ "${return_code:-1}" == "0" ]] && check_service_status model-gateway >/dev/null && check_model_gateway_status "$url"; then
  model_gateway_set_metadata "$url" || true
  check_model_server_chat_completion "$url" "$(get_deploy_value MODEL_PUBLISHER)/$(get_deploy_value MODEL_NAME)" >/dev/null || model_server_status=Unhealthy
  model_gateway_status=Healthy
  model_server_status="${model_server_status:-Healthy}"
fi
model_gateway_status="${model_gateway_status:-Unhealthy}"
model_server_status="${model_server_status:--}"

if [[ "${return_code:-1}" == "0" ]] && check_service_status observability-stack >/dev/null; then
  observability_status=Healthy
fi
observability_status="${observability_status:-Unhealthy}"

echo "##########"
echo ""

## Restore stdout and close the saved descriptor
exec 1>&3
exec 3>&-

print_model_gateway_status "$url" "$model_gateway_status"
echo ""

print_model_server_status "$model_server_status"
echo ""

echo "\
# Observability
  URL: $url/grafana
  User: $(get_deploy_value GF_SECURITY_ADMIN_USER)
  Password: $(unwrap_quote "$(get_deploy_value GF_SECURITY_ADMIN_PASSWORD)")
  Status: $observability_status"

if [[ ${return_code:-0} -gt 0 ]]; then
  exit ${return_code:-0}
fi

[[ "$model_gateway_status" != "Unhealthy" ]] && [[ "$model_server_status" != "Unhealthy" ]] && [[ "$observability_status" != "Unhealthy" ]]
