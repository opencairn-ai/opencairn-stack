#!/usr/bin/env bash

source "$root/scripts/common.sh"

model_gateway_env_setup() {
  local OTARI_SECRET_KEY
  val[OTARI_MASTER_KEY]=$(get_default_value OTARI_MASTER_KEY || echo otari-mk-$(openssl rand -hex 32))
  val[OTARI_PROVIDER_USER_IDENTIFIER_KEY]=$(get_default_value OTARI_PROVIDER_USER_IDENTIFIER_KEY || openssl rand -hex 32)
  val[MODEL_GATEWAY_POSTGRES_PASSWORD]=$(get_default_value MODEL_GATEWAY_POSTGRES_PASSWORD || openssl rand -hex 32)

  if ! OTARI_SECRET_KEY=$(get_default_value OTARI_SECRET_KEY); then
    docker compose --env-file "$example" pull --policy missing model-gateway
    OTARI_SECRET_KEY=$(docker compose --env-file "$example" run --rm --no-deps --quiet model-gateway otari gen-secret-key)
  fi
  val[OTARI_SECRET_KEY]="$OTARI_SECRET_KEY"
}

model_gateway_set_metadata() {
  local OTARI_MASTER_KEY
  OTARI_MASTER_KEY=$(get_deploy_value OTARI_MASTER_KEY)

  local url="$1"

  local scheme="${url%%://*}"             # http[s]
  local authority="${url#*://}"
  local authority="${authority%%[/?#]*}"  # domain:port
  local model
  local model_metadata
  local _provider="local"
  model="$(get_deploy_value MODEL_PUBLISHER)/$(get_deploy_value MODEL_NAME)"
  model_metadata=$(parse_model_metadata "$(eval_default RECIPE_DIR)")

  input_modalities=$(jq '
.modalities.input | map(
    if split("/")[0] == "application" then split("/")[1] | select(IN("pdf"))
    else split("/")[0] | select(IN("text", "image", "audio", "video"))
    end
  ) | unique | if length == 0 then null else . end
' <<< "$model_metadata")

  curl -fsS --max-time 10 --insecure --resolve "$authority:127.0.0.1" -X PUT "$scheme://$authority/api/v1/model-overrides/$_provider:$model" \
    -H "Authorization: Bearer $OTARI_MASTER_KEY" -H "Content-Type: application/json" \
    -d "$(jq --argjson input_modalities "$input_modalities" '
{
  tool_call: .capabilities.tools.supported,
  reasoning: .capabilities.reasoning.supported,
  structured_output: .capabilities.structured_output,
  input_modalities: $input_modalities
}' <<< "$model_metadata")" >/dev/null

  curl -fsS --max-time 10 --insecure --resolve "$authority:127.0.0.1" "$scheme://$authority/api/v1/pricing" \
    -H "Authorization: Bearer $OTARI_MASTER_KEY" -H "Content-Type: application/json" \
    -d "$(jq --arg model_key "$_provider:$model" '
{
  model_key: $model_key,
  rates: .cost
}' <<< "$model_metadata")" >/dev/null
}

check_model_gateway_status() {
  local url="$1"

  local scheme="${url%%://*}"             # http[s]
  local authority="${url#*://}"
  local authority="${authority%%[/?#]*}"  # domain:port

  curl -fsS --max-time 10 --insecure --resolve "$authority:127.0.0.1" "$scheme://$authority/api/v1/health/readiness" | jq -e '.status=="healthy"' >/dev/null
}

check_model_server_status() {
  local OTARI_MASTER_KEY
  OTARI_MASTER_KEY=$(get_deploy_value OTARI_MASTER_KEY)

  local url="$1"

  local scheme="${url%%://*}"             # http[s]
  local authority="${url#*://}"
  local authority="${authority%%[/?#]*}"  # domain:port
  local _provider="local"

  curl -fsS --max-time 10 --insecure --resolve "$authority:127.0.0.1" "$scheme://$authority/v1/models" -H "Authorization: Bearer $OTARI_MASTER_KEY" | jq -e --arg provider "$_provider" 'any(.data[]; .owned_by==$provider)'
}

check_model_server_chat_completion() {
  local OTARI_MASTER_KEY
  OTARI_MASTER_KEY=$(get_deploy_value OTARI_MASTER_KEY)

  local url="$1"

  local scheme="${url%%://*}"             # http[s]
  local authority="${url#*://}"
  local authority="${authority%%[/?#]*}"  # domain:port
  local model="$2"
  local _provider="local"

  # Check that the model server responds to a chat request
  curl -fsS --max-time 60 --insecure --resolve "$authority:127.0.0.1" "$scheme://$authority/v1/chat/completions" \
    -H "Authorization: Bearer $OTARI_MASTER_KEY" -H "Content-Type: application/json" \
    -d "$(jq -n --arg model "$_provider:$model" '{
  user: "default",
  model: $model,
  messages: [{"role": "user", "content": "Hello"}]
}')"
}

print_model_gateway_status() {
  local OTARI_MASTER_KEY
  OTARI_MASTER_KEY=$(get_deploy_value OTARI_MASTER_KEY)

  local url="$1"
  local status="$2"

  local scheme="${url%%://*}"             # http[s]
  local authority="${url#*://}"
  local authority="${authority%%[/?#]*}"  # domain:port
  local bootstrap_key

  bootstrap_key=$(docker compose logs --no-log-prefix model-gateway 2>&1 | grep -Exm1 "tk-[^ ]+" || echo)

  echo "\
# Model Gateway
  URL: $url
  Master key: $OTARI_MASTER_KEY"
  if [[ -n "$bootstrap_key" ]]; then
    echo "\
  Bootstrap API key: $bootstrap_key"
  fi
  echo "\
  Status: $status"
}
