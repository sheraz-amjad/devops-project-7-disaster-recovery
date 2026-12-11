# Runbook: Regional Failover

## When to Execute
- Primary region (us-east-1) is unreachable for >5 minutes
- RDS primary is down with no recovery ETA
- AWS reports a regional outage affecting our services

## RTO/RPO Targets

| Tier | RTO | RPO | Services |
|------|-----|-----|----------|
| Critical | 15 min | 1 hour | TaskFlow API, Database |
| Standard | 1 hour | 4 hours | Monitoring, Dashboards |
| Low | 4 hours | 24 hours | CI/CD, Dev tools |

## Failover Steps

### Automated (Route53)
DNS failover is automatic when the health check fails 3 consecutive times (30s).
No action needed — traffic routes to DR ALB.

### Manual — Database
1. **Promote RDS read replica**
   ```bash
   ./scripts/failover.sh
   ```
2. Wait for promotion (~5-10 min)
3. Verify writes work on promoted instance

### Manual — Kubernetes
1. Switch context to DR cluster
2. Restore from latest Velero backup
3. Verify pods are healthy

### Manual — Full Failover Script
```bash
export DR_REGION=us-west-2
export DR_CLUSTER=taskflow-dr
export DR_DB_IDENTIFIER=taskflow-dr-replica
./scripts/failover.sh
```

## Verification

| Check | Command | Expected |
|-------|---------|----------|
| App health | `curl https://taskflow.example.com/api/health` | `{"status":"healthy"}` |
| DB writes | `curl -X POST .../api/tasks -d '{"title":"DR test"}'` | 201 Created |
| DNS | `dig taskflow.example.com` | DR region ALB IP |
| Pods | `kubectl get pods -n taskflow` | 3/3 Running |

## Failback

After primary region recovers:
1. Resync data from DR → Primary
2. Re-establish RDS replication (Primary as source)
3. Verify S3 replication is active
4. Update Route53 to point back to primary
5. Monitor for 24 hours before decommissioning DR promotion

## Escalation
If failover takes >15 min: escalate to VP Engineering.
