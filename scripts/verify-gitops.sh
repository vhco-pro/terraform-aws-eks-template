#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

render() {
  local app=$1 chart=$2 namespace=$3 account=$4
  local release
  release=$(yq -er '.metadata.name' "$app")
  yq -e '.apiVersion == "argoproj.io/v1alpha1" and .kind == "Application" and .metadata.namespace == "argocd"' "$app" >/dev/null
  [[ $(yq -er '.spec.source.chart' "$app") == "$chart" ]]
  [[ $(yq -er '.spec.destination.namespace' "$app") == "$namespace" ]]
  yq -e '.spec.source.helm.valuesObject' "$app" > "$scratch/values.yaml"
  helm template "$release" "$chart" --repo "$(yq -er '.spec.source.repoURL' "$app")" \
    --version "$(yq -er '.spec.source.targetRevision' "$app")" --namespace "$namespace" \
    --kube-version 1.34.0 --include-crds --values "$scratch/values.yaml" > "$scratch/$chart.yaml"
  for field in '.metadata.name' '.spec.template.spec.serviceAccountName'; do
    local kind=ServiceAccount
    if [[ $field != .metadata.name ]]; then kind=Deployment; fi
    yq -e "select(.kind == \"$kind\" and $field == \"$account\") | .metadata.name" "$scratch/$chart.yaml" >/dev/null
  done
  printf 'Rendered %s for %s/%s\n' "$chart" "$namespace" "$account"
}

eso=examples.d/management/gitops/external-secrets.yaml
lbc=examples.d/workload/gitops/aws-load-balancer-controller.yaml
yq -e '.spec.destination.server == "https://kubernetes.default.svc"' "$eso" >/dev/null
render "$eso" external-secrets external-secrets external-secrets
for crd in externalsecrets secretstores; do
  yq -e "select(.kind == \"CustomResourceDefinition\" and .metadata.name == \"$crd.external-secrets.io\") | .spec.versions[] | select(.name == \"v1\" and .served)" "$scratch/external-secrets.yaml" >/dev/null
done

yq -e '.spec.destination.name == .spec.source.helm.valuesObject.clusterName and .spec.source.helm.valuesObject.enableServiceMutatorWebhook == false' "$lbc" >/dev/null
render "$lbc" aws-load-balancer-controller kube-system aws-load-balancer-controller
for option in cluster-name aws-region aws-vpc-id; do
  yq -e "select(.kind == \"Deployment\") | .spec.template.spec.containers[].args[] | select(test(\"^--$option=.+\"))" "$scratch/aws-load-balancer-controller.yaml" >/dev/null
done

workload=examples.d/workload/gitops
render "$workload/external-dns.yaml" external-dns external-dns external-dns
yq -e 'select(.kind == "Deployment") | .spec.template.spec.containers[].args[] | select(. == "--domain-filter=example.org")' "$scratch/external-dns.yaml" >/dev/null
render "$workload/metrics-server.yaml" metrics-server kube-system metrics-server
render "$workload/cert-manager.yaml" cert-manager cert-manager cert-manager
yq -e 'select(.kind == "CustomResourceDefinition" and .metadata.name == "certificates.cert-manager.io")' "$scratch/cert-manager.yaml" >/dev/null
