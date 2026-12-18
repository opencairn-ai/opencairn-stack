#!/usr/bin/env bash

set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd)
cd "$root"

source "$root/scripts/common.sh"

## Save the original stdout, then redirect stdout to stderr
exec 3>&1
exec 1>&2

_start=true

while [[ $# -gt 0 ]]
do
  _arg="$1"; shift
  case "${_arg}" in
    --no-start) _start=false ;;
    -h | --help | *)
    if [[ "${_arg}" != "-h" ]] && [[ "${_arg}" != "--help" ]]
    then
      echo "Unknown option [${_arg}]"
    fi
    echo "Usage: $(basename "$0") [OPTION]"
    echo "--no-start "
    exit 1
    ;;
  esac
done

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
select_step model "model name" "${model_opts[@]}"
IFS=/ read -r model_name model_publisher <<< "$model"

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

## Restore stdout and close the saved descriptor
exec 1>&3
exec 3>&-

if $_start; then
  "$root/start.sh" --model-server
fi
