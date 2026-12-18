#!/usr/bin/env bash

## macOS has bash 3.2. If a newer bash is available, calling script starts again with it.
if (( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 403 )); then
  for b in /opt/homebrew/bin/bash /usr/local/bin/bash; do
    [ -x "$b" ] || continue
    "$b" -c '(( BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] < 403 ))' >/dev/null 2>&1 && continue
    exec "$b" "$0" "$@"
  done
  echo "bash version 4.3 or later is required. Install it with:  brew install bash" >&2
  echo "For more information, visit https://brew.sh/" >&2
  exit 1
fi

check_dependencies() {
  local tool
  for tool in curl jq openssl docker; do
    if ! command -v "$tool" >/dev/null; then
      echo "Setup requires '$tool'. Install it and run setup again." >&2
      return 1
    fi
  done
  if ! docker compose version >/dev/null 2>&1; then
    echo "Setup requires Docker Compose. Install it and run setup again." >&2
    return 1
  fi
  if ! docker info >/dev/null 2>&1; then
    echo "Setup cannot connect to the Docker daemon. Start Docker run setup again." >&2
    return 1
  fi
  if ! yq -p=toml -o=json - <<< 'check = true' >/dev/null 2>&1; then
    echo "Setup requires yq with TOML support. Install it from https://github.com/mikefarah/yq and run setup again." >&2
    return 1
  fi
}

## Write the file .env from the source file. For each active KEY=value line, if the key is in the array val, replace the value. Keep each commented line and each other line without a change.
## This function needs these globals from the caller: val (the array of new values) and out (the path of the output file).
write_env() (
  local tmp
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" == "#"* ]]; then printf '%s\n' "$line"; continue; fi
    key=${line%%=*}
    [[ "$line" == *=* && -n "${val[$key]+set}" ]] && line="$key=${val[$key]}"
    printf '%s\n' "$line"
  done < "$1" > "$tmp"
  chmod 600 "$tmp"
  mv "$tmp" "$out"
  trap - EXIT

  echo "Configuration saved in $(basename "$out")"
)

check_hardware_target() {
  case "$1" in
  nvidia*)
    nvidia-smi -L >/dev/null 2>&1 ;;
  cpu*)
    true ;;
  *)
    false ;;
  esac
}

## Get the default value of a key. Read the key from the example file.
_get_default_value() {
  local key="$1"
  local src="$2"
  local matches
  local -a lines
  matches=$(grep -h "^$key=" "$src" | grep -v "replace_with_random_value" | cut -d"=" -f2-) || return $?
  mapfile -t lines <<< "$matches"
  printf '%s' "${lines[0]}"
}

get_default_value() {
  _get_default_value "$1" "$example"
}

get_deploy_value() {
  [[ "$source_env" != "$example" ]] && _get_default_value "$1" "$source_env"
}

eval_default() {
  docker compose --env-file "$source_env" config --environment | grep -m1 "^$1=" | cut -d"=" -f2-
}

## Make a value safe to store in .env: escape each single quote, then wrap the whole value in single quotes.
wrap_quote() {
  local val=$1
  [[ -n "$val" ]] || return 0
  val="${val//\'/\\\'}"
  echo "'$val'"
}

## Reverse wrap_quote: remove the wrapping single quotes, then restore each escaped single quote.
unwrap_quote() {
  local val=$1
  [[ -n "$val" ]] || return 0

  if [[ "$val" == \'*\' ]]; then
    val=${val:1:-1}  # remove leading and trailing quotes
    val="${val//\\\'/\'}"
  fi

  printf '%s\n' "$val"
}

_prompt_password_default() {
  local -n ref=$1
  local password_confirm
  local def=${2:-$(get_default_value $1)}
  def=$(unwrap_quote "$def")
  local placeholder=""
  if [ ! -z "$def" ]; then
    placeholder="***"
  fi
  while :; do
    read -rsp "$1${prompt_hint:- [$placeholder]}: " ref || exit $?; echo
    [[ -n "$ref" ]] || ref=$def
    [[ -z "$ref" ]] && continue
    [[ "$ref" == *"\\"* ]] && { echo "  A backslash (\) is not a permitted character. Type the value again."; continue; }
    read -rsp "$1${prompt_hint:- [$placeholder]} (confirm): " password_confirm || exit $?; echo
    [[ -n "$password_confirm" ]] || password_confirm=$def
    [[ "$ref" != "$password_confirm" ]] && { echo "  The two values are different. Type the value again."; continue; }
    break
  done
  ref=$(wrap_quote "$ref")
}

## Run a prompt function again until its value is not empty.
not_empty() {
  local -n ref=$2
  local def=${3:-$(get_default_value $2)}
  def=$(unwrap_quote "$def")
  local prompt_hint
  if [[ -z "$def" ]]; then
    prompt_hint=" (required)"
  fi
  while :; do
    "$@"
    [[ -z "$ref" ]] && continue
    break
  done
}

## Read a hidden value with a default two times; empty input keeps the default. The two values must agree. The value must not be empty.
prompt_password_default() {
  not_empty _prompt_password_default "$@"
}

## Visible input with a default; empty input keeps the default
prompt_visible_default() {
  local -n ref=$1
  local def=${2:-$(get_default_value $1)}
  read -rp "$1${prompt_hint:- [$def]}: " ref || exit $?
  [[ -n "$ref" ]] || ref=$def
}

## Hidden input with a default; empty input keeps the default
prompt_secret_default() {
  local -n ref=$1
  local def=${2:-$(get_default_value $1)}
  def=$(unwrap_quote "$def")
  local placeholder=""
  if [ ! -z "$def" ]; then
    placeholder="***"
  fi
  while :; do
    read -rsp "$1${prompt_hint:- [$placeholder]}: " ref || exit $?; echo
    [[ -n "$ref" ]] || ref=$def
    [[ "$ref" == *"\\"* ]] && { echo "  A backslash (\) is not a permitted character. Type the value again."; continue; }
    break
  done
  ref=$(wrap_quote "$ref")
}

## Read a yes or no answer. Enter accepts the displayed default.
confirm() {
  local reply
  local default=${2:-false}
  local choices
  if $default; then
    choices="Y/n"
    default=y
  else
    choices="y/N"
    default=n
  fi
  while :; do
    read -rp "$1 [$choices]: " reply || exit $?
    case "${reply:-$default}" in
      [yY]) return 0 ;;
      [nN]) return 1 ;;
      *) echo "Enter y or n" ;;
    esac
  done
}

check_stack_deployed() {
  local services
  services=$(docker compose ps --services --all)
  [[ -n "$services" ]]
}

print_section() {
  echo "
=== $1 ==="
}

check_service_status() {
  docker inspect --format '{{.State.Health.Status}}' $(docker compose ps -q $1) | grep -qx healthy
}

is_deploy_service() {
  docker compose --env-file "$source_env" config --services | grep -Fx "$1" >/dev/null
}

is_stack_deployed() {
  local running_services
  running_services=$(docker compose ps --services --all || echo)
  [[ -n "${running_services}" ]]
}

parse_model_metadata() {
  yq -p=toml -o=json - < "./$1/model.toml"
}
