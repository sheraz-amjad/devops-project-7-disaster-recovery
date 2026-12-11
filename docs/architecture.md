# Architecture

## Multi-Region Disaster Recovery

```
┌─────────────────────────┐         ┌─────────────────────────┐
│   PRIMARY (us-east-1)   │         │      DR (us-west-2)     │
│                         │         │                         │
│  ┌───────┐ ┌──────────┐│         │┌──────────┐ ┌───────┐  │
│  │  EKS  │ │ RDS      ││  Async  ││ RDS Read │ │  EKS  │  │
│  │Cluster│ │ Primary  ││────────→││ Replica  │ │Standby│  │
│  └───┬───┘ └──────────┘│ Repl.   │└──────────┘ └───────┘  │
│      │                  │         │                         │
│  ┌───┴──┐  ┌──────────┐│  Cross  │┌──────────┐            │
│  │ ALB  │  │  S3      ││ Region  ││  S3      │            │
│  └──┬───┘  │  Bucket  ││────────→││  Replica │            │
│     │      └──────────┘│  Repl.  │└──────────┘            │
└─────┼──────────────────┘         └─────────────────────────┘
      │
      ▼
┌──────────────────────────────────────────────────────┐
│              Route53 (DNS Failover)                    │
│  Primary health check fails → auto-route to DR ALB   │
└──────────────────────────────────────────────────────┘

Velero: Hourly K8s backups → S3 (replicated to DR region)
```

## RTO/RPO Matrix

| Component | RPO | RTO | Mechanism |
|-----------|-----|-----|-----------|
| DNS | 0 (instant) | 30s | Route53 health check failover |
| Database | ~seconds | 5-10 min | Cross-region read replica promotion |
| K8s state | 1 hour | 10 min | Velero backup + restore |
| Object storage | ~minutes | 0 (instant) | S3 cross-region replication |
| **Overall** | **1 hour** | **15 min** | Combined |

## Backup Strategy

| Schedule | Scope | Retention | Storage |
|----------|-------|-----------|---------|
| Hourly | Critical K8s resources | 7 days | S3 (cross-region) |
| Daily | Full namespace backup | 30 days | S3 (cross-region) |
| Weekly | Full cluster snapshot | 90 days | S3 Glacier |

## Failover Decision Tree

```
Alert: Primary region unhealthy
        │
        ▼
Is it a transient issue? ───Yes──→ Wait 5 min, re-check
        │ No
        ▼
AWS status page confirms outage? ───Yes──→ Execute failover.sh
        │ No
        ▼
Can we recover primary in <15min? ───Yes──→ Fix primary
        │ No
        ▼
Execute failover.sh
```

## Trade-offs

| Decision | Why | Alternative |
|----------|-----|-------------|
| Active-passive over active-active | Simpler, cheaper ($0 when idle) | Active-active — lower RTO but 2x cost |
| Cross-region read replica | Near-zero RPO for database | Periodic snapshots — cheaper, higher RPO |
| Velero over etcd backup | Namespace-level restore, portable | etcd — cluster-level, all-or-nothing |
| Route53 failover | Automatic DNS rerouting | Manual DNS — cheaper, slower RTO |
| Quarterly DR drills | Catch config drift before incidents | Annual — cheaper, more risk |
