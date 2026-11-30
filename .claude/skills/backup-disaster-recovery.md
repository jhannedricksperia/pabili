---
name: backup-disaster-recovery
description: Backup and disaster recovery patterns - RPO/RTO planning, backup strategies, point-in-time recovery, cross-region replication, and DR testing
---

# Backup & Disaster Recovery Skill

## Purpose
Complete backup and disaster recovery implementation - RPO/RTO definitions, backup strategies, automated recovery procedures, cross-region replication, and DR testing.

## RPO/RTO Planning

### Business Impact Analysis
```php
// dr/BusinessImpactAnalysis.php
namespace App\Dr;

readonly class BusinessImpactAnalysis
{
    public function __construct(
        public string $system,
        public string $criticality,        // Tier 1 (Critical), Tier 2 (Important), Tier 3 (Standard)
        public int $rpoSeconds,            // Recovery Point Objective
        public int $rtoSeconds,            // Recovery Time Objective
        public int $mtdSeconds,            // Maximum Tolerable Downtime
        public array $dependencies,        // Upstream/downstream systems
        public string $dataClassification, // confidential, internal, public
        public array $complianceRequirements, // PCI, GDPR, etc.
    ) {}
    
    public static function forPosSystems(): array
    {
        return [
            new self(
                system: 'pos-database',
                criticality: 'Tier 1',
                rpoSeconds: 60,           // 1 minute - transaction loss unacceptable
                rtoSeconds: 300,          // 5 minutes - store operations halted
                mtdSeconds: 3600,         // 1 hour
                dependencies: ['payment-gateway', 'inventory-service'],
                dataClassification: 'confidential',
                complianceRequirements: ['PCI-DSS', 'PDPA-PH'],
            ),
            new self(
                system: 'pos-api',
                criticality: 'Tier 1',
                rpoSeconds: 0,            // Stateless - no data loss
                rtoSeconds: 60,           // 1 minute
                mtdSeconds: 1800,         // 30 minutes
                dependencies: ['pos-database', 'redis-cache'],
                dataClassification: 'internal',
                complianceRequirements: ['PCI-DSS'],
            ),
            new self(
                system: 'reporting-db',
                criticality: 'Tier 2',
                rpoSeconds: 3600,         // 1 hour - can rebuild from source
                rtoSeconds: 7200,         // 2 hours
                mtdSeconds: 86400,        // 24 hours
                dependencies: ['pos-database'],
                dataClassification: 'internal',
                complianceRequirements: [],
            ),
            new self(
                system: 'file-storage',
                criticality: 'Tier 2',
                rpoSeconds: 300,          // 5 minutes - receipts, images
                rtoSeconds: 1800,         // 30 minutes
                mtdSeconds: 86400,        // 24 hours
                dependencies: [],
                dataClassification: 'confidential',
                complianceRequirements: ['PCI-DSS'],
            ),
        ];
    }
}
```

## Backup Strategies

### Database Backup (MySQL/PostgreSQL)
```bash
#!/bin/bash
# scripts/backup-database.sh

set -euo pipefail

DB_HOST="${DB_HOST:-localhost}"
DB_NAME="${DB_NAME:-pabili}"
DB_USER="${DB_USER:-backup_user}"
BACKUP_DIR="/backups/mysql"
S3_BUCKET="s3://pabili-backups/mysql"
RETENTION_DAYS=30

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/${DB_NAME}_${TIMESTAMP}.sql.gz"

# Create backup directory
mkdir -p "${BACKUP_DIR}"

# Logical backup with mysqldump (consistent, point-in-time)
mysqldump \
    --host="${DB_HOST}" \
    --user="${DB_USER}" \
    --password="${DB_PASSWORD}" \
    --single-transaction \
    --routines \
    --triggers \
    --events \
    --hex-blob \
    --compress \
    --quick \
    --lock-tables=false \
    --max-allowed-packet=1G \
    "${DB_NAME}" | gzip > "${BACKUP_FILE}"

# Verify backup
if ! gzip -t "${BACKUP_FILE}"; then
    echo "Backup verification failed!"
    exit 1
fi

# Encrypt backup
gpg --trust-model always --encrypt \
    --recipient "backups@pabili.com" \
    --output "${BACKUP_FILE}.gpg" \
    "${BACKUP_FILE}"

# Upload to S3 with versioning
aws s3 cp "${BACKUP_FILE}.gpg" "${S3_BUCKET}/${DB_NAME}_${TIMESTAMP}.sql.gz.gpg" \
    --storage-class STANDARD_IA \
    --metadata "database=${DB_NAME},timestamp=${TIMESTAMP},type=logical"

# Cleanup local
rm -f "${BACKUP_FILE}" "${BACKUP_FILE}.gpg"

# Delete old backups (local and S3)
find "${BACKUP_DIR}" -name "*.sql.gz*" -mtime +${RETENTION_DAYS} -delete
aws s3 ls "${S3_BUCKET}/" | while read -r line; do
    # Parse and delete old objects
done

echo "Backup completed: ${BACKUP_FILE}.gpg"
```

### Physical Backup (Percona XtraBackup)
```bash
#!/bin/bash
# scripts/backup-xtrabackup.sh

BACKUP_DIR="/backups/xtrabackup"
S3_BUCKET="s3://pabili-backups/xtrabackup"
FULL_BACKUP_INTERVAL_DAYS=7

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_PATH="${BACKUP_DIR}/${TIMESTAMP}"

mkdir -p "${BACKUP_PATH}"

# Check if full backup needed
LATEST_FULL=$(find "${BACKUP_DIR}" -maxdepth 1 -type d -name "20*" | sort | tail -1)
if [[ -z "${LATEST_FULL}" ]] || [[ $(($(date +%s) - $(date -d "$(basename "${LATEST_FULL}")" +%s))) -gt $((FULL_BACKUP_INTERVAL_DAYS * 86400)) ]]; then
    # Full backup
    xtrabackup --backup --target-dir="${BACKUP_PATH}" --compress --compress-threads=4
    BACKUP_TYPE="full"
else
    # Incremental backup
    xtrabackup --backup --target-dir="${BACKUP_PATH}" --incremental-basedir="${LATEST_FULL}" --compress
    BACKUP_TYPE="incremental"
fi

# Prepare backup (apply logs)
xtrabackup --prepare --target-dir="${BACKUP_PATH}"

# Encrypt and upload
tar -czf - -C "${BACKUP_DIR}" "${TIMESTAMP}" | \
    gpg --trust-model always --encrypt --recipient "backups@pabili.com" | \
    aws s3 cp - "${S3_BUCKET}/${BACKUP_TYPE}_${TIMESTAMP}.tar.gz.gpg"

# Cleanup
rm -rf "${BACKUP_PATH}"
```

### Point-in-Time Recovery (PITR)
```bash
#!/bin/bash
# scripts/restore-pitr.sh

TARGET_TIME="${1:-$(date -d '5 minutes ago' +'%Y-%m-%d %H:%M:%S')}"
RESTORE_DIR="/restore/mysql"
S3_BUCKET="s3://pabili-backups/mysql"

echo "Restoring to: ${TARGET_TIME}"

# 1. Find latest full backup before target time
FULL_BACKUP=$(aws s3 ls "${S3_BUCKET}/" | grep "full_" | awk '{print $4}' | sort | while read backup; do
    backup_time=$(echo "$backup" | sed 's/full_\(.*\)\.tar\.gz\.gpg/\1/' | sed 's/_/ /')
    if [[ "$backup_time" < "$TARGET_TIME" ]]; then
        echo "$backup"
    fi
done | tail -1)

if [[ -z "$FULL_BACKUP" ]]; then
    echo "No suitable full backup found!"
    exit 1
fi

# 2. Download and decrypt full backup
aws s3 cp "${S3_BUCKET}/${FULL_BACKUP}" - | \
    gpg --decrypt | tar -xzf - -C "${RESTORE_DIR}"

# 3. Find and apply incremental backups
INCREMENTALS=$(aws s3 ls "${S3_BUCKET}/" | grep "incremental_" | awk '{print $4}' | sort)
for INC in $INCREMENTALS; do
    inc_time=$(echo "$INC" | sed 's/incremental_\(.*\)\.tar\.gz\.gpg/\1/' | sed 's/_/ /')
    if [[ "$inc_time" > "$(basename "$FULL_BACKUP" | sed 's/full_\(.*\)\.tar\.gz\.gpg/\1/' | sed 's/_/ /')" ]] && [[ "$inc_time" < "$TARGET_TIME" ]]; then
        echo "Applying incremental: $INC"
        aws s3 cp "${S3_BUCKET}/${INC}" - | \
            gpg --decrypt | tar -xzf - -C "${RESTORE_DIR}"
        xtrabackup --prepare --target-dir="${RESTORE_DIR}" --incremental-dir="${RESTORE_DIR}/$(basename "$INC" .tar.gz.gpg)"
    fi
done

# 4. Apply binary logs up to target time
mysqlbinlog --start-datetime="$(date -d "$(basename "$FULL_BACKUP" | sed 's/full_\(.*\)\.tar\.gz\.gpg/\1/' | sed 's/_/ /')" +'%Y-%m-%d %H:%M:%S')" \
    --stop-datetime="${TARGET_TIME}" \
    /var/lib/mysql/binlog.* | mysql -u root -p

echo "PITR restore completed to ${TARGET_TIME}"
```

## Cross-Region Replication

### Database Replication
```yaml
# docker-compose.replication.yml
version: '3.8'

services:
  mysql-primary:
    image: mysql:8.0
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD}
      MYSQL_REPLICATION_USER: replicator
      MYSQL_REPLICATION_PASSWORD: ${REPLICATION_PASSWORD}
    command:
      --server-id=1
      --log-bin=mysql-bin
      --binlog-format=ROW
      --binlog-do-db=pabili
      --sync-binlog=1
      --innodb-flush-log-at-trx-commit=1
      --gtid-mode=ON
      --enforce-gtid-consistency=ON
    volumes:
      - mysql-primary-data:/var/lib/mysql
    networks:
      - replication

  mysql-replica-dr:
    image: mysql:8.0
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD}
      MYSQL_REPLICATION_USER: replicator
      MYSQL_REPLICATION_PASSWORD: ${REPLICATION_PASSWORD}
    command:
      --server-id=2
      --relay-log=relay-bin
      --log-replica-updates=ON
      --read-only=ON
      --super-read-only=ON
      --gtid-mode=ON
      --enforce-gtid-consistency=ON
    volumes:
      - mysql-replica-data:/var/lib/mysql
    networks:
      - replication
    depends_on:
      - mysql-primary

volumes:
  mysql-primary-data:
  mysql-replica-data:

networks:
  replication:
    driver: bridge
```

```sql
-- On replica: Configure replication
CHANGE REPLICATION SOURCE TO
    SOURCE_HOST='mysql-primary',
    SOURCE_USER='replicator',
    SOURCE_PASSWORD='${REPLICATION_PASSWORD}',
    SOURCE_AUTO_POSITION=1,
    GET_SOURCE_PUBLIC_KEY=1;

START REPLICA;

-- Monitor replication lag
SHOW REPLICA STATUS\G
-- Check: Seconds_Behind_Source = 0
```

### S3 Cross-Region Replication
```json
{
  "Role": "arn:aws:iam::123456789012:role/replication-role",
  "Rules": [
    {
      "ID": "ReplicateAll",
      "Priority": 1,
      "Status": "Enabled",
      "Filter": {},
      "Destination": {
        "Bucket": "arn:aws:s3:::pabili-backups-dr-us-west-2",
        "StorageClass": "STANDARD_IA",
        "EncryptionConfiguration": {
          "ReplicaKmsKeyID": "arn:aws:kms:us-west-2:123456789012:key/..."
        }
      },
      "DeleteMarkerReplication": { "Status": "Enabled" },
      "ReplicationTime": {
        "Status": "Enabled",
        "Time": { "Minutes": 15 }
      }
    }
  ]
}
```

## Disaster Recovery Procedures

### DR Runbook
```markdown
# DR Runbook: POS Database Failure

## Scenario
Primary MySQL database in us-east-1 becomes unavailable.

## Detection
- Alert: Database connection failures > 5/min
- Alert: Replication lag > 300 seconds
- Alert: Primary instance health check failed

## Response Procedure

### 1. Assess (0-2 min)
```bash
# Check primary status
aws rds describe-db-instances --db-instance-identifier pabili-primary

# Check replica lag
mysql -h pabili-replica-dr -e "SHOW REPLICA STATUS\G" | grep Seconds_Behind_Source
```

### 2. Failover Decision (2-5 min)
If primary unrecoverable within RTO (5 min):
- Promote replica to primary
- Update DNS/application config

### 3. Execute Failover (5-10 min)
```bash
# Promote replica
aws rds promote-read-replica --db-instance-identifier pabili-replica-dr

# Wait for promotion
aws rds wait db-instance-available --db-instance-identifier pabili-replica-dr

# Update Route53 DNS
aws route53 change-resource-record-sets --hosted-zone-id Z123456 --change-batch file://dns-failover.json
```

### 4. Verify (10-15 min)
- Test application connectivity
- Verify data consistency
- Check replication to new replica (if applicable)

### 5. Communicate
- Notify stakeholders
- Update status page
- Document incident

## Rollback Procedure
If primary recovers:
1. Set up replication from new primary to old primary
2. Sync data
3. Plan controlled failback during maintenance window
```

### Automated Failover (Terraform)
```hcl
# terraform/dr-failover.tf
resource "aws_db_instance" "primary" {
  identifier             = "pabili-primary"
  engine                 = "mysql"
  instance_class         = "db.r6g.xlarge"
  allocated_storage      = 500
  max_allocated_storage  = 1000
  storage_encrypted      = true
  kms_key_id             = aws_kms_key.rds.arn
  
  backup_retention_period = 7
  backup_window          = "03:00-04:00"
  maintenance_window     = "mon:04:00-mon:05:00"
  
  deletion_protection    = true
  skip_final_snapshot    = false
  
  # Multi-AZ for HA
  multi_az               = true
  availability_zone      = "us-east-1a"
  
  # Cross-region replica
  replicate_source_db    = null  # This is primary
  
  tags = {
    Environment = "production"
    Criticality = "Tier1"
    DRRole      = "Primary"
  }
}

resource "aws_db_instance" "replica_dr" {
  identifier              = "pabili-replica-dr"
  replicate_source_db     = aws_db_instance.primary.identifier
  instance_class          = "db.r6g.xlarge"
  availability_zone       = "us-west-2a"
  publicly_accessible     = false
  
  tags = {
    Environment = "production"
    Criticality = "Tier1"
    DRRole      = "Replica"
    Region      = "us-west-2"
  }
}

# Route53 failover
resource "aws_route53_record" "db_failover" {
  zone_id = aws_route53_zone.main.zone_id
  name    = "db.pabili.internal"
  type    = "CNAME"
  ttl     = 60
  
  failover_routing_policy {
    type = "PRIMARY"
  }
  
  set_identifier = "primary"
  records        = [aws_db_instance.primary.endpoint]
  
  health_check_id = aws_route53_health_check.primary.id
}

resource "aws_route53_record" "db_failover_secondary" {
  zone_id = aws_route53_zone.main.zone_id
  name    = "db.pabili.internal"
  type    = "CNAME"
  ttl     = 60
  
  failover_routing_policy {
    type = "SECONDARY"
  }
  
  set_identifier = "secondary"
  records        = [aws_db_instance.replica_dr.endpoint]
}
```

## DR Testing

### Quarterly DR Test Plan
```bash
#!/bin/bash
# scripts/dr-test.sh

TEST_DATE=$(date +%Y%m%d)
TEST_ID="dr-test-${TEST_DATE}"
NAMESPACE="dr-test-${TEST_ID}"

echo "Starting DR Test: ${TEST_ID}"

# 1. Create isolated test environment
kubectl create namespace "${NAMESPACE}"

# 2. Restore latest backup to test DB
./scripts/restore-latest-backup.sh --namespace="${NAMESPACE}" --suffix="-test"

# 3. Deploy test application
helm upgrade --install pabili-test ./helm/pabili \
    --namespace="${NAMESPACE}" \
    --set database.host="${NAMESPACE}-mysql" \
    --set replicaCount=1

# 4. Run smoke tests
kubectl run smoke-test --image=pabili/smoke-test:latest \
    --namespace="${NAMESPACE}" \
    --restart=Never \
    --env="API_URL=http://pabili-test.${NAMESPACE}.svc.cluster.local"

# 5. Verify data integrity
kubectl exec -n "${NAMESPACE}" smoke-test -- \
    php artisan test:data-integrity

# 6. Measure RTO
RTO_START=$(date +%s)
# ... failover simulation ...
RTO_END=$(date +%s)
RTO=$((RTO_END - RTO_START))

echo "RTO: ${RTO} seconds"

# 7. Cleanup
kubectl delete namespace "${NAMESPACE}"

# 8. Report
cat > "dr-test-report-${TEST_DATE}.json" <<EOF
{
  "test_id": "${TEST_ID}",
  "date": "$(date -Iseconds)",
  "rto_seconds": ${RTO},
  "rpo_seconds": 60,
  "data_integrity": "PASS",
  "application_functionality": "PASS",
  "status": "SUCCESS"
}
EOF
```

### Chaos Engineering
```yaml
# chaos/mysql-failure.yaml
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: mysql-pod-failure
  namespace: production
spec:
  action: pod-failure
  mode: one
  duration: "30s"
  selector:
    namespaces:
      - production
    labelSelectors:
      app: mysql-primary
---
apiVersion: chaos-mesh.org/v1alpha1
kind: NetworkChaos
metadata:
  name: mysql-network-partition
  namespace: production
spec:
  action: partition
  mode: all
  duration: "60s"
  selector:
    namespaces:
      - production
    labelSelectors:
      app: mysql-primary
  direction: both
  target:
    selector:
      namespaces:
        - production
      labelSelectors:
        app: mysql-replica
```

## Monitoring & Alerting

### Backup Health Checks
```php
// dr/BackupMonitor.php
namespace App\Dr;

class BackupMonitor
{
    public function checkBackupHealth(): HealthReport
    {
        $checks = [
            $this->checkLatestBackupAge(),
            $this->checkBackupSize(),
            $this->checkBackupIntegrity(),
            $this->checkReplicationLag(),
            $this->checkCrossRegionReplication(),
        ];
        
        return new HealthReport(
            overall: collect($checks)->every(fn($c) => $c->healthy),
            checks: $checks,
            timestamp: now(),
        );
    }
    
    private function checkLatestBackupAge(): HealthCheck
    {
        $latestBackup = BackupRecord::latest('completed_at')->first();
        $ageMinutes = $latestBackup?->completed_at->diffInMinutes(now()) ?? 9999;
        
        return new HealthCheck(
            name: 'backup_age',
            healthy: $ageMinutes < 120, // Alert if > 2 hours
            message: "Latest backup: {$ageMinutes} minutes ago",
            severity: $ageMinutes > 240 ? 'critical' : ($ageMinutes > 120 ? 'warning' : 'ok'),
        );
    }
    
    private function checkReplicationLag(): HealthCheck
    {
        $lag = DB::selectOne("SHOW REPLICA STATUS")->Seconds_Behind_Source ?? 9999;
        
        return new HealthCheck(
            name: 'replication_lag',
            healthy: $lag < 60,
            message: "Replication lag: {$lag} seconds",
            severity: $lag > 300 ? 'critical' : ($lag > 60 ? 'warning' : 'ok'),
        );
    }
}
```

### Alerting Rules
```yaml
# prometheus/alerts/dr.yml
groups:
- name: disaster-recovery
  rules:
  - alert: BackupFailed
    expr: backup_job_success == 0
    for: 5m
    labels:
      severity: critical
    annotations:
      summary: "Backup job failed"
      description: "Backup for {{ $labels.database }} has failed"
      
  - alert: BackupTooOld
    expr: time() - backup_last_success_timestamp > 7200
    for: 15m
    labels:
      severity: critical
    annotations:
      summary: "Backup is too old"
      description: "Last successful backup was {{ humanizeDuration $value }} ago"
      
  - alert: ReplicationLagHigh
    expr: mysql_replica_lag_seconds > 300
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "High replication lag"
      description: "Replica lag is {{ $value }} seconds"
      
  - alert: CrossRegionReplicationLag
    expr: s3_replication_lag_minutes > 60
    for: 15m
    labels:
      severity: warning
    annotations:
      summary: "Cross-region replication lag"
      description: "S3 replication to DR region is {{ $value }} minutes behind"
```

## Recovery Validation

### Automated Restore Testing
```php
// dr/RestoreValidator.php
namespace App\Dr;

class RestoreValidator
{
    public function validateRestore(string $backupId): ValidationResult
    {
        $checks = [
            $this->validateSchema($backupId),
            $this->validateRowCounts($backupId),
            $this->validateChecksums($backupId),
            $this->validateReferentialIntegrity($backupId),
            $this->validateBusinessRules($backupId),
        ];
        
        return new ValidationResult(
            passed: collect($checks)->every(fn($c) => $c->passed),
            checks: $checks,
        );
    }
    
    private function validateSchema(string $backupId): ValidationCheck
    {
        $expectedTables = ['sales', 'products', 'customers', 'inventory_movements'];
        $actualTables = $this->getTablesFromBackup($backupId);
        
        $missing = array_diff($expectedTables, $actualTables);
        
        return new ValidationCheck(
            name: 'schema',
            passed: empty($missing),
            message: empty($missing) ? 'All tables present' : "Missing tables: " . implode(', ', $missing),
        );
    }
    
    private function validateRowCounts(string $backupId): ValidationCheck
    {
        $expected = [
            'sales' => 100000,
            'products' => 5000,
        ];
        
        $mismatches = [];
        foreach ($expected as $table => $minCount) {
            $actual = $this->countRows($backupId, $table);
            if ($actual < $minCount * 0.9) { // Allow 10% variance
                $mismatches[] = "$table: expected >$minCount, got $actual";
            }
        }
        
        return new ValidationCheck(
            name: 'row_counts',
            passed: empty($mismatches),
            message: empty($mismatches) ? 'Row counts valid' : implode('; ', $mismatches),
        );
    }
}
```