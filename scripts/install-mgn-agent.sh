#!/usr/bin/env bash
# Installs the AWS Application Migration Service (MGN) replication agent on the Azure VM.
# Uses SHORT LIVED credentials from your AWS SSO session, not an IAM user's access keys.
# They expire within the hour; the agent then uses credentials MGN issues to it.
set -euo pipefail

RG="${RG:-rg-lakeview-legacy}"
VM="${VM:-legacy-portal-01}"
REGION="${REGION:-us-east-2}"
PROFILE="${AWS_PROFILE:-lakeview-dev}"

CREDS="$(aws configure export-credentials --profile "$PROFILE" --format process)"
KEY_ID="$(echo "$CREDS" | python3 -c 'import sys,json;print(json.load(sys.stdin)["AccessKeyId"])')"
SECRET="$(echo "$CREDS" | python3 -c 'import sys,json;print(json.load(sys.stdin)["SecretAccessKey"])')"
TOKEN="$(echo "$CREDS" | python3 -c 'import sys,json;print(json.load(sys.stdin)["SessionToken"])')"

INSTALLER="https://aws-application-migration-service-${REGION}.s3.${REGION}.amazonaws.com/latest/linux/aws-replication-installer-init"

echo "Installing the MGN agent on $VM (takes a few minutes)..."
az vm run-command invoke --resource-group "$RG" --name "$VM" --command-id RunShellScript \
  --scripts "set -e; cd /tmp && curl -sSfo aws-replication-installer-init '$INSTALLER' && chmod +x aws-replication-installer-init && ./aws-replication-installer-init --region '$REGION' --aws-access-key-id '$KEY_ID' --aws-secret-access-key '$SECRET' --aws-session-token '$TOKEN' --no-prompt" \
  --query 'value[0].message' -o tsv | tail -20
