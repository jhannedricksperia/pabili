---
name: mysql-optimization
description: MySQL performance tuning, indexing strategies, query optimization, and scaling techniques
---

# MySQL Optimization Skill

## Purpose
Comprehensive MySQL performance tuning for high-throughput applications.

## Indexing Strategy

### Index Types
```sql
-- Primary Key (Clustered Index in InnoDB)
CREATE TABLE orders (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ...
);

-- Secondary Indexes (Non-clustered)
CREATE INDEX idx_orders_customer_status ON orders (customer_id, status);
CREATE INDEX idx_orders_created_at ON orders (created_at);

-- Composite Index: Equality -> Range -> Sort
-- WHERE customer_id = ? AND status = ? ORDER BY created_at DESC
CREATE INDEX idx_orders_customer_status_created ON orders (customer_id, status, created_at DESC);

-- Covering Index (includes all selected columns)
CREATE INDEX idx_orders_covering ON orders (customer_id, status, created_at, total_amount);

-- Partial/Filtered Index (MySQL 8.0+)
CREATE INDEX idx_orders_pending ON orders (customer_id, created_at) 
WHERE status = 'pending';

-- Full-text Search
ALTER TABLE products ADD FULLTEXT INDEX ft_name_description (name, description);
SELECT * FROM products WHERE MATCH(name, description) AGAINST('+iphone -case' IN BOOLEAN MODE);
```

### Index Rules
| Rule | Example |
|------|---------|
| Leftmost prefix | `(a,b,c)` works for `a`, `a,b`, `a,b,c` |
| Equality first | `WHERE a=1 AND b>2` → index `(a,b)` |
| Range last | `WHERE a=1 AND b>2 AND c=3` → index `(a,b)` only |
| Avoid functions on indexed columns | `WHERE DATE(created_at) = ?` ❌ → `WHERE created_at >= ? AND created_at < ?` ✅ |

### Analyze Index Usage
```sql
EXPLAIN FORMAT=JSON SELECT * FROM orders WHERE customer_id = 123 AND status = 'pending';

-- Check if index used
SHOW INDEX FROM orders;
ANALYZE TABLE orders;

-- Find unused indexes
SELECT * FROM sys.schema_unused_indexes;
```

## Query Optimization

### EXPLAIN Analysis
```sql
EXPLAIN FORMAT=JSON SELECT o.*, c.name 
FROM orders o
JOIN customers c ON o.customer_id = c.id
WHERE o.status = 'pending' 
AND o.created_at > '2024-01-01'
ORDER BY o.total_amount DESC
LIMIT 20;

-- Key things to check:
-- "type": "ref" (good), "ALL" (bad - full table scan)
-- "key": which index used
-- "rows": estimated rows examined
-- "filtered": percentage filtered after index
-- "Using index": covering index
-- "Using temporary": needs temp table (bad)
-- "Using filesort": sorting without index (bad)
```

### Common Optimizations
```sql
-- ❌ Bad: SELECT *
SELECT * FROM orders WHERE customer_id = 123;

-- ✅ Good: Select only needed columns
SELECT id, order_number, total_amount, status FROM orders WHERE customer_id = 123;

-- ❌ Bad: OFFSET pagination (slow for large offsets)
SELECT * FROM orders ORDER BY created_at DESC LIMIT 20 OFFSET 10000;

-- ✅ Good: Cursor pagination
SELECT * FROM orders WHERE created_at < '2024-01-15 10:00:00' ORDER BY created_at DESC LIMIT 20;

-- ❌ Bad: IN with subquery
SELECT * FROM orders WHERE customer_id IN (SELECT id FROM customers WHERE tier = 'premium');

-- ✅ Good: JOIN
SELECT o.* FROM orders o
JOIN customers c ON o.customer_id = c.id
WHERE c.tier = 'premium';

-- ❌ Bad: OR across indexes
SELECT * FROM orders WHERE customer_id = 123 OR email = 'john@example.com';

-- ✅ Good: UNION ALL
SELECT * FROM orders WHERE customer_id = 123
UNION ALL
SELECT * FROM orders WHERE email = 'john@example.com';
```

### Join Optimization
```sql
-- Small table drives large table
-- Put most restrictive filter first

EXPLAIN SELECT * FROM orders o
INNER JOIN customers c ON o.customer_id = c.id
WHERE c.tier = 'premium' AND o.status = 'confirmed';

-- Ensure join columns indexed on BOTH sides
CREATE INDEX idx_orders_customer ON orders (customer_id);
CREATE INDEX idx_customers_tier ON customers (tier);
```

## Configuration Tuning

### InnoDB Settings (my.cnf)
```ini
[mysqld]
# Buffer pool: 70-80% of RAM
innodb_buffer_pool_size = 8G
innodb_buffer_pool_instances = 8

# Log files: 256MB-1GB each
innodb_log_file_size = 512M
innodb_log_files_in_group = 2

# Flush behavior
innodb_flush_log_at_trx_commit = 1  -- ACID (0 or 2 for performance)
innodb_flush_method = O_DIRECT

# Concurrency
innodb_thread_concurrency = 0  -- 0 = auto
innodb_read_io_threads = 8
innodb_write_io_threads = 8

# Deadlock detection
innodb_deadlock_detect = ON

# Statistics
innodb_stats_persistent = ON
innodb_stats_auto_recalc = ON
```

### Connection Settings
```ini
max_connections = 500
thread_cache_size = 50
table_open_cache = 4000
table_definition_cache = 2000

# Timeouts
wait_timeout = 300
interactive_timeout = 300
net_read_timeout = 30
net_write_timeout = 30
```

### Query Cache (MySQL 5.7 only - removed in 8.0)
```ini
# Don't use query cache in high-concurrency write workloads
query_cache_type = 0
query_cache_size = 0
```

## Partitioning

### Range Partitioning (Time-series)
```sql
CREATE TABLE orders (
    id BIGINT UNSIGNED AUTO_INCREMENT,
    customer_id BIGINT UNSIGNED,
    status ENUM('pending','confirmed','shipped'),
    total_amount BIGINT,
    created_at DATETIME NOT NULL,
    PRIMARY KEY (id, created_at)
)
PARTITION BY RANGE (YEAR(created_at)) (
    PARTITION p2022 VALUES LESS THAN (2023),
    PARTITION p2023 VALUES LESS THAN (2024),
    PARTITION p2024 VALUES LESS THAN (2025),
    PARTITION p2025 VALUES LESS THAN (2026),
    PARTITION pmax VALUES LESS THAN MAXVALUE
);

-- Query only scans relevant partition
EXPLAIN SELECT * FROM orders WHERE created_at >= '2024-01-01' AND created_at < '2024-02-01';
```

### Subpartitioning
```sql
PARTITION BY RANGE (YEAR(created_at))
SUBPARTITION BY HASH (customer_id)
SUBPARTITIONS 4 (
    PARTITION p2024 VALUES LESS THAN (2025),
    PARTITION p2025 VALUES LESS THAN (2026)
);
```

## Read Replicas & Scaling

### Replication Setup
```ini
# Primary
[mysqld]
server_id = 1
log_bin = mysql-bin
binlog_format = ROW
gtid_mode = ON
enforce_gtid_consistency = ON

# Replica
[mysqld]
server_id = 2
relay_log = relay-bin
read_only = ON
super_read_only = ON
```

### Read/Write Splitting (Laravel)
```php
// config/database.php
'mysql' => [
    'read' => [
        'host' => ['replica-1', 'replica-2'],
    ],
    'write' => [
        'host' => 'primary',
    ],
    'sticky' => true, // Use write connection after write
],
```

## Monitoring & Maintenance

### Key Metrics
```sql
-- Buffer pool hit rate
SHOW GLOBAL STATUS LIKE 'Innodb_buffer_pool_read%';
-- Hit rate = 1 - (Innodb_buffer_pool_reads / Innodb_buffer_pool_read_requests)

-- Slow queries
SHOW GLOBAL STATUS LIKE 'Slow_queries';

-- Connections
SHOW GLOBAL STATUS LIKE 'Threads_connected';
SHOW GLOBAL STATUS LIKE 'Max_used_connections';

-- Lock waits
SHOW GLOBAL STATUS LIKE 'Innodb_row_lock%';

-- Deadlocks
SHOW ENGINE INNODB STATUS\G
```

### Maintenance Tasks
```sql
-- Update statistics
ANALYZE TABLE orders, customers, products;

-- Rebuild fragmented tables
OPTIMIZE TABLE orders;

-- Check table size
SELECT 
    table_name,
    ROUND(data_length/1024/1024, 2) AS data_mb,
    ROUND(index_length/1024/1024, 2) AS index_mb,
    ROUND((data_length+index_length)/1024/1024, 2) AS total_mb
FROM information_schema.tables
WHERE table_schema = 'your_db'
ORDER BY total_mb DESC;
```

### pt-online-schema-change (Safe DDL)
```bash
# Alter table without locks
pt-online-schema-change \
  --alter "ADD INDEX idx_new (col1, col2)" \
  D=db,t=orders \
  --execute \
  --max-load Threads_running=50 \
  --critical-load Threads_running=100
```

## Common Anti-Patterns

| Anti-Pattern | Solution |
|-------------|----------|
| `SELECT *` | Select specific columns |
| No indexes on FK | Add indexes on all foreign keys |
| `LIKE '%term%'` | Use full-text search or prefix `LIKE 'term%'` |
| `ORDER BY RAND()` | Use `OFFSET RAND() * count` |
| EAV model | Use JSON column or proper normalization |
| UUID as PK (random) | Use ULID/ordered UUID or BIGINT |
| Large OFFSET | Cursor-based pagination |
| Single-row inserts | Batch inserts (100-1000 rows) |