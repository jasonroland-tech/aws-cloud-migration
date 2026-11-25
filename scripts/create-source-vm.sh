#!/usr/bin/env bash
# Creates the "legacy" source server in Azure. Port 80 is open to YOUR IP only; there is no SSH rule.
# Commands reach the VM through Azure Run Command instead.
set -euo pipefail

RG="${RG:-rg-lakeview-legacy}"
LOCATION="${LOCATION:-centralus}"
VM="${VM:-legacy-portal-01}"
MY_IP="$(curl -s https://checkip.amazonaws.com)"

az group create --name "$RG" --location "$LOCATION" --output none
az vm create \
  --resource-group "$RG" --name "$VM" \
  --image Ubuntu2204 --size Standard_B1s \
  --admin-username lakeviewadmin --generate-ssh-keys \
  --custom-data "$(dirname "$0")/../source/cloud-init.yaml" \
  --public-ip-sku Standard --nsg-rule NONE \
  --tags project=lakeview-migration role=legacy-portal \
  --output none

az network nsg rule create --resource-group "$RG" --nsg-name "${VM}NSG" \
  --name allow-http-from-me --priority 100 --direction Inbound --access Allow \
  --protocol Tcp --destination-port-ranges 80 --source-address-prefixes "$MY_IP/32" --output none

IP="$(az vm show -d -g "$RG" -n "$VM" --query publicIps -o tsv)"
echo "Source server: http://$IP  (give cloud-init 2 to 3 minutes)"
