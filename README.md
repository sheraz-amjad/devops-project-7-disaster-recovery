# Multi-Region Disaster Recovery Platform

Active-passive disaster recovery across two AWS regions with automated DNS failover, cross-region RDS replication, S3 replication, Velero K8s backups, and scripted failover/failback procedures. Includes quarterly DR drill automation and incident runbooks.

## Architecture

```
PRIMARY (us-east-1)              DR (us-west-2)
┌──────────────────┐    Async    ┌──────────────────┐
│ EKS + RDS + S3   │───────────→│ EKS + RDS Replica │
│ (active)         │  Repl.     │ + S3 (standby)    │
└────────┬─────────┘            └────────┬──────────┘
         │                               │
         └───────────┬───────────────────┘
                     ▼
              Route53 Failover
         (auto DNS on health fail)
```

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Infrastructure | Terraform (multi-region modules) |
| DNS Failover | Route53 health checks + failover routing |
| Database DR | RDS cross-region read replica → promotion |
| Object Storage DR | S3 cross-region replication |
| K8s Backup | Velero (hourly + daily schedules) |
| DR Automation | Bash scripts (failover + drill) |
| CI | GitHub Actions (Terraform validate + tfsec) |

## RTO/RPO Targets

| Metric | Target | How |
|--------|--------|-----|
| **RTO** | 15 minutes | Route53 auto-failover + scripted restore |
| **RPO** | 1 hour | Hourly Velero backups + async DB replication |

## Project Structure

```
├── terraform/
│   └── modules/
│       ├── primary-region/     # VPC, RDS, S3 with replication
│       ├── dr-region/          # DR VPC, RDS replica, S3 target
│       └── global/             # Route53 failover, IAM replication role
├── velero/
│   ├── schedules/              # Hourly + daily backup schedules
│   └── restore-plans/          # Full restore with post-hooks
├── scripts/
│   ├── failover.sh             # One-command regional failover
│   └── dr-drill.sh             # Quarterly drill with auto-report
├── docs/
│   ├── architecture.md
│   ├── runbooks/failover-runbook.md
│   └── drills/                 # Auto-generated drill reports
└── .github/workflows/
    └── dr-validation.yml       # Terraform validate + tfsec + weekly check
```

## Quick Start

### Deploy Infrastructure
```bash
cd terraform/environments/primary
terraform init && terraform apply

cd ../dr
terraform init && terraform apply
```

### Install Velero
```bash
velero install \
  --provider aws \
  --bucket taskflow-primary-us-east-1 \
  --backup-location-config region=us-east-1 \
  --snapshot-location-config region=us-east-1

kubectl apply -f velero/schedules/
```

### Run a DR Drill
```bash
chmod +x scripts/dr-drill.sh
./scripts/dr-drill.sh
```

### Execute Failover
```bash
chmod +x scripts/failover.sh
./scripts/failover.sh
```

## DR Drill Schedule

| Frequency | Drill Type | Scope |
|-----------|-----------|-------|
| Weekly | Backup verification | Confirm Velero backups exist and are <1h old |
| Monthly | Restore test | Restore to isolated namespace, verify data |
| Quarterly | Full failover drill | Promote DR, restore K8s, verify app health |

## License

MIT
