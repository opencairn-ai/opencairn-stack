#!/usr/bin/env bash

set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd)
cd "$root"

source "$root/scripts/common.sh"
source "$root/components/model-gateways/otari/setup.sh"

## Redirect stdout to stderr
exec 1>&2

example="$root/.env.example"
out="$root/.env"

[[ -f "$out" ]] || { echo "The file $(basename "$out") does not exist. Run ./setup.sh first."; exit 1; }

## Use the file .env as the source.
source_env="$out"

declare -A val=()

print_section "Model selection"

## Find the recipes. A recipe is a directory with a compose.yaml file.
## Each recipe path is HARDWARE_TARGET/MODEL_NAME/MODEL_PUBLISHER/MODEL_SERVER.
mapfile -t recipes < <(cd "$root/recipes" && find * -name compose.yaml | sort)
recipes=("${recipes[@]%/compose.yaml}")
((${#recipes[@]})) || { echo "The script found no recipe in $root/recipes/."; exit 1; }

## Select one value for a step.
## $1 is the output variable. $2 is the label.
## The other arguments are the options.
select_step() {
  local -n _out=$1
  local name=$2
  shift 2
  local -a opts=("$@")
  ((${#opts[@]})) || { echo "No $name is available"; return 1; }
  if [[ ${#opts[@]} -eq 1 ]]; then
    echo "Only one $name is available. The system selected ${opts[0]}."
    _out="${opts[0]}"
    return 0
  fi
  local choice=""
  PS3="Select the $name: "
  select choice in "${opts[@]}"; do
    [[ -n "$choice" ]] && break
    echo "  The selection is not correct"
  done
  [[ -n "$choice" ]] || { echo "No $name was selected"; return 1; }
  _out=$choice
  echo ""
}

## Select the hardware.
mapfile -t hw_opts < <(
for r in "${recipes[@]}"; do
  if check_hardware_target "$r"; then
    echo "$r" | cut -d"/" -f1
  fi
done | sort -u)
select_step hardware_target "hardware target" "${hw_opts[@]}"

## Select the model. Keep only the recipes for the hardware.
mapfile -t by_hw < <(for r in "${recipes[@]}"; do echo "$r" | grep "^$hardware_target/" | cut -d"/" -f2- || true ; done | sort -u)
mapfile -t model_opts < <(for r in "${by_hw[@]}"; do echo "$r" | cut -d"/" -f1-2 ; done | sort -u)
mapfile -t model_opts < <(for mo in "${model_opts[@]}"; do echo "${mo#*/}/${mo%/*}" ; done | sort -u)
select_step model "model name" "${model_opts[@]}"
IFS=/ read -r model_publisher model_name <<< "$model"

## Select the model server. Keep only the recipes for the hardware and the model.
mapfile -t by_hwm < <(for r in "${by_hw[@]}"; do echo "$r" | grep "^$model_name/$model_publisher/" | cut -d"/" -f3- || true ; done | sort -u)
mapfile -t server_opts < <(for r in "${by_hwm[@]}"; do echo "$r" | cut -d"/" -f1 ; done | sort -u)
select_step model_server "model server" "${server_opts[@]}"

val[HARDWARE_TARGET]="$hardware_target"
val[MODEL_NAME]="$model_name"
val[MODEL_PUBLISHER]="$model_publisher"
val[MODEL_SERVER]="$model_server"

write_env "$source_env"
echo ""

if [[ "${1:-}" != "--no-start" ]]; then
  return_code=1
  echo "Downloading container images and model files can take several minutes"
  if confirm "Start the model server?"; then
    return_code=0
    docker compose up -d --force-recreate --wait model-server || return_code=$?
    if [[ "$return_code" != "0" ]]; then
      echo "\
Failed to start the model server. To check the docker logs:
  docker compose logs model-server"
    fi
  fi
  echo "##########"
  echo ""

  if [[ "$return_code" != "0" ]]; then
    echo "\
To start the model server manually:
  docker compose up -d --force-recreate --wait model-server"
    echo ""
    exit $return_code
  fi

  URI_SCHEME=$(get_deploy_value URI_SCHEME)
  STACK_DOMAIN=$(get_deploy_value STACK_DOMAIN)
  STACK_DOMAIN="${STACK_DOMAIN:-localhost}"
  STACK_PORT=$(get_deploy_value STACK_PORT)

  check_service_status model-gateway >/dev/null
  model_gateway_set_metadata "$URI_SCHEME" "$STACK_DOMAIN:$STACK_PORT"
  check_model_gateway_status "$URI_SCHEME" "$STACK_DOMAIN:$STACK_PORT" "$(get_deploy_value MODEL_PUBLISHER)/$(get_deploy_value MODEL_NAME)" >/dev/null
fi
