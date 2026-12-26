#!/usr/bin/env bash
set -euo pipefail

cd -- "$(git rev-parse --show-toplevel)"
repo=$PWD
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

pin() {
  awk -v tool="$1" '$1 == tool { print $2 }' "$repo/.tool-versions"
}

check_version() {
  local tool=$1 expected
  expected=$(pin "$tool")
  if [[ $2 != "$expected" ]]; then
    printf '%s %s is required, found %s\n' "$tool" "$expected" "$2" >&2
    exit 1
  fi
}

check_version terraform "$(terraform version -json | jq -er .terraform_version)"
check_version opentofu "$(tofu version -json | jq -er .terraform_version)"
check_version terraform-docs "$(terraform-docs --version | awk '{sub(/^v/, "", $3); print $3}')"
check_version tflint "$(tflint --version | awk 'NR == 1 {print $3}')"
check_version trivy "$(trivy --config /dev/null --version | awk 'NR == 1 {print $2}')"
check_version gitleaks "$(gitleaks version)"
check_version actionlint "$(actionlint -version | awk 'NR == 1 {sub(/^v/, ""); print}')"
check_version helm "$(helm version --template '{{ .Version }}' | sed 's/^v//')"
check_version yq "$(yq --version | awk '{sub(/^v/, "", $NF); print $NF}')"

actionlint

git ls-files --deduplicate -z | tar --no-recursion --null -T - -cf "$scratch/source.tar"
mkdir "$scratch/tree"
tar -xf "$scratch/source.tar" -C "$scratch/tree"
cd -- "$scratch/tree"
gitleaks dir --no-banner --redact=100 .
scripts/verify-gitops.sh

export TF_IN_AUTOMATION=1
export TF_PLUGIN_CACHE_DIR="$scratch/providers"
mkdir "$TF_PLUGIN_CACHE_DIR"
# Use the registry and ignore workstation-specific development overrides.
export TF_CLI_CONFIG_FILE="$scratch/terraform.rc"
: > "$TF_CLI_CONFIG_FILE"
unset TF_DATA_DIR

modules=(. modules/argocd-management modules/argocd-registration modules/argocd-target)
examples=(examples.d/management examples.d/automated/workload
  examples.d/automated/registration examples.d/declarative/workload tests/emulator)

terraform fmt -check -recursive -no-color
terraform-docs .
for example in "${examples[@]}"; do
  terraform -chdir="$example" init -backend=false -input=false -lockfile=readonly -no-color
  terraform -chdir="$example" validate -no-color
done
for module in "${modules[@]}"; do
  diff -u "$repo/$module/README.md" "$module/README.md"
  # Test each reusable module with the provider version locked by its caller.
  lock=examples.d/management/.terraform.lock.hcl
  if [[ $module == modules/argocd-registration ]]; then
    lock=examples.d/automated/registration/.terraform.lock.hcl
  fi
  cp "$lock" "$module/.terraform.lock.hcl"
  terraform -chdir="$module" init -backend=false -input=false -lockfile=readonly -no-color
  terraform -chdir="$module" validate -no-color
done
for root in "${modules[@]}" "${examples[@]}"; do
  tflint --config="$PWD/.tflint.hcl" --chdir="$root" --format=compact
done
terraform test -no-color

# The committed example locks use Terraform registry addresses. Resolve each
# reusable module separately with OpenTofu in a clean tree and provider cache.
mkdir "$scratch/tofu-tree" "$scratch/tofu-providers"
tar -xf "$scratch/source.tar" -C "$scratch/tofu-tree"
export TF_PLUGIN_CACHE_DIR="$scratch/tofu-providers"
tofu -chdir="$scratch/tofu-tree" fmt -check -recursive -no-color
for module in "${modules[@]}"; do
  tofu -chdir="$scratch/tofu-tree/$module" init -backend=false -input=false -no-color
  tofu -chdir="$scratch/tofu-tree/$module" validate -no-color
done
tofu -chdir="$scratch/tofu-tree" test -no-color

printf '{}\n' > "$scratch/trivy.yaml"
trivy config --config "$scratch/trivy.yaml" --cache-dir "$scratch/trivy" --misconfig-scanners terraform \
  --skip-check-update --skip-version-check --disable-telemetry --exit-code 1 .
