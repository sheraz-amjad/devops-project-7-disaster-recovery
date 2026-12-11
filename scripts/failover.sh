#!/usr/bin/env bash
set -euo pipefail

DR_REGION="${DR_REGION:-us-west-2}"
DR_CLUSTER="${DR_CLUSTER:-taskflow-dr}"
DR_DB_IDENTIFIER="${DR_DB_IDENTIFIER:-taskflow-dr-replica}"

echo "=================================================="
echo "  DISASTER RECOVERY FAILOVER — $(date -u)"
echo "=================================================="
echo ""
echo "DR Region:  $DR_REGION"
echo "DR Cluster: $DR_CLUSTER"
echo ""

# Step 1: Verify DR region is reachable
echo "==> Step 1: Verifying DR region connectivity..."
aws sts get-caller-identity --region "$DR_REGION" > /dev/null
echo "    DR region accessible"

# Step 2: Promote RDS read replica to standalone
echo "==> Step 2: Promoting RDS read replica..."
aws rds promote-read-replica \
    --db-instance-identifier "$DR_DB_IDENTIFIER" \
    --region "$DR_REGION"

echo "    Waiting for promotion (this takes 5-10 minutes)..."
aws rds wait db-instance-available \
    --db-instance-identifier "$DR_DB_IDENTIFIER" \
    --region "$DR_REGION"
echo "    RDS replica promoted to standalone"

# Step 3: Update Kubernetes config to point to new DB
echo "==> Step 3: Switching kubectl context to DR cluster..."
aws eks update-kubeconfig --name "$DR_CLUSTER" --region "$DR_REGION"

echo "==> Step 4: Restoring from latest Velero backup..."
LATEST_BACKUP=$(velero backup get --output json | jq -r '.items | sort_by(.metadata.creationTimestamp) | last | .metadata.name')
echo "    Using backup: $LATEST_BACKUP"

velero restore create "dr-failover-$(date +%s)" \
    --from-backup "$LATEST_BACKUP" \
    --wait

# Step 5: Verify application health
echo "==> Step 5: Verifying application health..."
kubectl wait --for=condition=available deployment/taskflow-backend -n taskflow --timeout=180s

HEALTH=$(kubectl exec -n taskflow deploy/taskflow-backend -- curl -sf http://localhost:5000/api/health 2>/dev/null || echo '{"status":"failed"}')
echo "    Health check: $HEALTH"

# Step 6: DNS failover happens automatically via Route53

echo ""
echo "=================================================="
echo "  FAILOVER COMPLETE"
echo "=================================================="
echo "  RDS:      Promoted to standalone in $DR_REGION"
echo "  K8s:      Restored from backup $LATEST_BACKUP"
echo "  DNS:      Route53 health check will redirect traffic"
echo "  Time:     $(date -u)"
echo ""
echo "  NEXT STEPS:"
echo "  1. Verify app at https://taskflow.example.com"
echo "  2. Monitor error rates in Grafana"
echo "  3. Notify stakeholders"
echo "  4. Begin incident report"
echo "=================================================="
