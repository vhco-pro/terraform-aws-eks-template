#!/usr/bin/env bash
set -euo pipefail

cd -- "$(git rev-parse --show-toplevel)"
engine=$(command -v terraform)
expected=$(awk '$1 == "terraform" { print $2 }' .tool-versions)
[[ $("$engine" version -json | jq -er .terraform_version) == "$expected" ]]
image=floci/floci@sha256:a1e100040c3930a17ac3cf475a26688bd9c11b87ddfed37a3064259312338687 # 2.7.0
scratch=$(mktemp -d)
container=
cleanup() {
  if [[ -n $container ]]; then
    docker rm -f "$container" >/dev/null 2>&1 || true
  fi
  rm -rf -- "$scratch"
}
trap cleanup EXIT

mkdir "$scratch/tree"
git ls-files --deduplicate -z | tar --no-recursion --null -T - -cf "$scratch/source.tar"
tar -xf "$scratch/source.tar" -C "$scratch/tree"
cd -- "$scratch/tree/tests/emulator"
export TF_IN_AUTOMATION=1 TF_CLI_CONFIG_FILE="$scratch/terraform.rc"
unset TF_DATA_DIR
: > "$TF_CLI_CONFIG_FILE"
"$engine" init -backend=false -input=false -lockfile=readonly -no-color

container=$(docker run --rm -d -p 127.0.0.1::4566 -e FLOCI_SERVICES_EKS_MOCK=true "$image")
port=$(docker port "$container" 4566/tcp)
port=${port##*:}
curl --noproxy '*' -fsS --retry 20 --retry-all-errors --retry-delay 1 --max-time 3 \
  "http://127.0.0.1:$port/_floci/health" >/dev/null

# Give the provider only synthetic credentials and loopback endpoints.
run() {
  env -i PATH="$PATH" HOME="$scratch" TF_IN_AUTOMATION=1 TF_CLI_CONFIG_FILE="$TF_CLI_CONFIG_FILE" \
    AWS_EC2_METADATA_DISABLED=true AWS_ENDPOINT_URL="http://127.0.0.1:$port" \
    TF_VAR_port="$port" TF_VAR_owner="$owner" "$engine" "$@"
}
owner=initial
run apply -auto-approve -input=false -no-color
run plan -detailed-exitcode -input=false -no-color
owner=updated
run apply -auto-approve -input=false -no-color
run plan -detailed-exitcode -input=false -no-color
run destroy -auto-approve -input=false -no-color
[[ -z $(run state list) ]]
