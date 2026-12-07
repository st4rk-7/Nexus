#!/bin/sh
# Applies Nexus to the cluster in $KUBECONFIG and waits for it to be ready.
# Usage: PUBLIC_IP=<vm ip> [DOMAIN=<name behind Cloudflare>] k8s/deploy.sh
set -eu
cd "$(dirname "$0")"
: "${PUBLIC_IP:?set PUBLIC_IP to the VM's public IP}"
# Browser origins the backend accepts: the raw IP, plus the domain if there is one.
ORIGINS="http://$PUBLIC_IP:8081${DOMAIN:+,https://$DOMAIN,http://$DOMAIN}"

kubectl create namespace nexus --dry-run=client -o yaml | kubectl apply -f -

# Secrets are generated once in the cluster and kept across deploys.
if ! kubectl -n nexus get secret nexus-secrets >/dev/null 2>&1; then
  kubectl -n nexus create secret generic nexus-secrets \
    --from-literal=JWT_SECRET="$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')" \
    --from-literal=ADMIN_PASSWORD="$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
fi
kubectl -n nexus create configmap nexus-config \
  --from-literal=CLIENT_ORIGIN="$ORIGINS" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f mongo.yaml -f backend.yaml -f frontend.yaml
# :latest images: restart so the pods pull the newest push.
kubectl -n nexus rollout restart deployment backend frontend
for d in mongo backend frontend; do
  kubectl -n nexus rollout status deployment "$d" --timeout=180s
done
echo "Nexus is up at http://$PUBLIC_IP:8081"
