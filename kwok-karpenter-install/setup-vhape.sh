#!/bin/bash
# Installs the VHAPE recommender and watcher from their Helm charts on Docker Hub
# and makes Prometheus scrape the recommender's /metrics endpoint.
#
# Chart versions come from ../.env (or the environment). Each chart pins the
# app image it installs (its appVersion), so only the chart version is set:
#   VHAPE_RECOMMENDER_VERSION  version of the vhape-recommender-chart
#   VHAPE_WATCHER_VERSION      version of the vhape-watcher-chart
# Must run after setup-vpa.sh: the recommender and watcher use the VPA CRDs.
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"
if [ -f "$ENV_FILE" ]; then
  set -a
  source "$ENV_FILE"
  set +a
fi

VHAPE_NAMESPACE="${VHAPE_NAMESPACE:-kube-system}"
VHAPE_CHART_REGISTRY="${VHAPE_CHART_REGISTRY:-oci://registry-1.docker.io/vtexlsd}"
VHAPE_RECOMMENDER_VERSION="${VHAPE_RECOMMENDER_VERSION:-0.4.0-policy-metrics}"
VHAPE_WATCHER_VERSION="${VHAPE_WATCHER_VERSION:-0.3.0}"

if ! command -v helm >/dev/null 2>&1; then
  echo "❌ helm not found. Run install-dependencies.sh first."
  exit 1
fi

echo "▶ Installing VHAPE recommender (chart $VHAPE_RECOMMENDER_VERSION) in $VHAPE_NAMESPACE"
helm upgrade --install vhape-recommender \
  "$VHAPE_CHART_REGISTRY/vhape-recommender-chart" \
  --version "$VHAPE_RECOMMENDER_VERSION" \
  --namespace "$VHAPE_NAMESPACE" \
  -f "$SCRIPT_DIR/configuration-files/vhape/vhape-recommender-values.yaml"

echo "▶ Installing VHAPE watcher (chart $VHAPE_WATCHER_VERSION) in $VHAPE_NAMESPACE"
helm upgrade --install vhape-watcher \
  "$VHAPE_CHART_REGISTRY/vhape-watcher-chart" \
  --version "$VHAPE_WATCHER_VERSION" \
  --namespace "$VHAPE_NAMESPACE"

echo "▶ Exposing VHAPE recommender metrics to Prometheus"
kubectl apply -f "$SCRIPT_DIR/configuration-files/vhape/vhape-recommender-metrics.yml"

kubectl rollout status deployment/vhape-recommender -n "$VHAPE_NAMESPACE" --timeout=300s
kubectl rollout status deployment/vhape-watcher -n "$VHAPE_NAMESPACE" --timeout=300s

echo "✅ VHAPE installed. Metrics available in Prometheus:"
echo "   - vhape_recommender_recommendation_target"
echo "   - vhape_recommender_recommendation_lowerbound"
echo "   - vhape_recommender_recommendation_upperbound"
