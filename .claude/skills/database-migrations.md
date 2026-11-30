---
name: database-migrations
description: Database migration strategies, versioning, rollback procedures, zero-downtime deployments, and schema evolution
---

# Database Migrations Skill

## Purpose
Safe, reliable database schema evolution with zero-downtime deployments and rollback capabilities.

## Migration Principles

### Core Rules
1. **Never modify applied migrations** — create new ones
2. **Always test rollback** — `migrate:rollback` must work
3. **Idempotent where possible** — `IF NOT EXISTS`, `IF EXISTS`
4. **Backward compatible** — app vN works with migration vN+1
5. **Small, focused** — one logical change per migration
6. **Descriptive names** — `add_status_to_orders` not `update_orders`

## Migration Structure

### Laravel Migration Template
```php
// database/migrations/2024_01_15_103000_add_status_to_orders_table.php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            // Add column with default for existing rows
            $table->enum('status', [
                'pending', 'confirmed', 'processing', 
                'shipped', 'delivered', 'cancelled', 'refunded'
            ])->default('pending')->after('customer_id');
            
            // Index for common queries
            $table->index(['status', 'created_at']);
        });
        
        // Backfill with explicit update (not in transaction for large tables)
        // DB::statement("UPDATE orders SET status = 'pending' WHERE status IS NULL");
    }
    
    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->dropIndex(['status', 'created_at']);
            $table->dropColumn('status');
        });
    }
};
```

### Complex Migration: Splitting Column
```php
// 1. Add new columns
Schema::table('customers', function (Blueprint $table) {
    $table->string('first_name', 100)->nullable()->after('name');
    $table->string('last_name', 100)->nullable()->after('first_name');
});

// 2. Backfill data (separate process for large tables)
DB::table('customers')->chunkById(1000, function ($customers) {
    foreach ($customers as $customer) {
        $parts = explode(' ', $customer->name, 2);
        DB::table('customers')->where('id', $customer->id)->update([
            'first_name' => $parts[0],
            'last_name' => $parts[1] ?? '',
        ]);
    }
});

// 3. Make NOT NULL
Schema::table('customers', function (Blueprint $table) {
    $table->string('first_name', 100)->nullable(false)->change();
    $table->string('last_name', 100)->nullable(false)->change();
});

// 4. Drop old column
Schema::table('customers', function (Blueprint $table) {
    $table->dropColumn('name');
});
```

## Zero-Downtime Migrations

### Safe Operations
| Operation | Safe? | Notes |
|-----------|-------|-------|
| `ADD COLUMN` (nullable, no default) | ✅ | Instant |
| `ADD COLUMN` (with default) | ⚠️ | Locks table in MySQL < 8.0 |
| `ADD COLUMN` (NOT NULL) | ❌ | Requires table rebuild |
| `DROP COLUMN` | ⚠️ | App must not reference |
| `RENAME COLUMN` | ❌ | Breaks app immediately |
| `CREATE INDEX` | ⚠️ | Use `ALGORITHM=INPLACE` or `CONCURRENTLY` |
| `DROP INDEX` | ✅ | Instant |
| `CHANGE TYPE` | ❌ | Table rebuild |

### PostgreSQL Concurrent Index
```php
public function up(): void
{
    // Non-blocking index creation
    DB::statement('CREATE INDEX CONCURRENTLY idx_orders_customer_status ON orders (customer_id, status)');
}

public function down(): void
{
    DB::statement('DROP INDEX CONCURRENTLY IF EXISTS idx_orders_customer_status');
}
```

### MySQL Online DDL
```php
public function up(): void
{
    Schema::table('orders', function (Blueprint $table) {
        // ALGORITHM=INPLACE avoids table copy
        $table->index(['status', 'created_at'])->algorithm('inplace');
    });
}
```

### Expand/Contract Pattern
```
DEPLOY v1 (Expand)
├── Add new column `status_v2` (nullable)
├── Add new table `order_statuses`
├── Write to BOTH old and new
└── Backfill new from old

DEPLOY v2 (Migrate)
├── Switch reads to new
├── Stop writing to old
└── Verify

DEPLOY v3 (Contract)
├── Drop old column `status`
├── Drop old table `order_status`
└── Rename `status_v2` → `status`
```

## Migration Strategies

### 1. Blue/Green Deployments
```bash
# 1. Run migrations on standby (green)
php artisan migrate --database=green --force

# 2. Verify green works
php artisan test --database=green

# 3. Switch traffic (load balancer / DNS)
# 4. Run migrations on old (blue) if needed
```

### 2. Rolling Deployments
```yaml
# Kubernetes deployment
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 1
    maxUnavailable: 0
    
# Pre-deploy hook runs migrations
lifecycle:
  preStop:
    exec:
      command: ["/bin/sh", "-c", "php artisan migrate --force"]
```

### 3. Feature Flags for Schema
```php
// App reads from new column when flag enabled
if (config('features.new_order_status')) {
    $status = $order->status_v2 ?? $order->status;
} else {
    $status = $order->status;
}
```

## Rollback Procedures

### Testing Rollbacks
```bash
# Test locally
php artisan migrate:fresh --seed
php artisan migrate:rollback --step=5
php artisan migrate --force

# Test in CI
- name: Test migrations
  run: |
    php artisan migrate:fresh --seed
    php artisan migrate:rollback --step=3
    php artisan migrate
```

### Manual Rollback (Emergency)
```sql
-- 1. Disable app writes (maintenance mode)
-- 2. Identify migration to rollback
SELECT * FROM migrations ORDER BY batch DESC, id DESC LIMIT 5;

-- 3. Manual SQL rollback
-- Example: Drop column added in migration
ALTER TABLE orders DROP COLUMN IF EXISTS status;

-- 4. Remove from migrations table
DELETE FROM migrations WHERE migration = '2024_01_15_103000_add_status_to_orders_table';

-- 5. Re-enable app
```

## Data Migrations

### Separate Data Migrations
```php
// database/data_migrations/2024_01_15_103000_migrate_customer_names.php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        // Run after schema migration
        DB::table('customers')->chunkById(500, function ($customers) {
            $updates = [];
            foreach ($customers as $customer) {
                $parts = explode(' ', $customer->name, 2);
                $updates[] = [
                    'id' => $customer->id,
                    'first_name' => $parts[0],
                    'last_name' => $parts[1] ?? '',
                ];
            }
            
            // Bulk update
            DB::table('customers')->upsert($updates, ['id'], ['first_name', 'last_name']);
        });
    }
    
    public function down(): void
    {
        // Reconstruct name
        DB::table('customers')->chunkById(500, function ($customers) {
            $updates = $customers->map(fn ($c) => [
                'id' => $c->id,
                'name' => trim("{$c->first_name} {$c->last_name}"),
            ])->toArray();
            
            DB::table('customers')->upsert($updates, ['id'], ['name']);
        });
    }
};
```

### Running Order
```bash
# Schema migrations first
php artisan migrate

# Then data migrations
php artisan migrate --path=database/data_migrations
```

## Version Control

### Migration Naming
```
# Format: YYYY_MM_DD_HHMMSS_action_table_description
2024_01_15_103000_create_orders_table.php
2024_01_15_110000_add_status_to_orders_table.php
2024_01_15_140000_create_order_items_table.php
2024_01_16_090000_add_index_to_orders_customer_status.php
2024_01_16_100000_rename_total_to_total_amount_in_orders_table.php
```

### Squashing Migrations
```bash
# After many migrations, squash for fresh installs
php artisan schema:dump --prune

# Creates database/schema.php
# New installs: load schema then run recent migrations
# Existing: normal migration path
```

## Testing Migrations

### Test Migration Up/Down
```php
// tests/Database/MigrationsTest.php
it('migrates and rolls back cleanly', function () {
    $this->artisan('migrate:fresh')->assertExitCode(0);
    $this->artisan('migrate:rollback')->assertExitCode(0);
    $this->artisan('migrate')->assertExitCode(0);
});

it('creates expected schema', function () {
    $this->artisan('migrate:fresh');
    
    $this->assertDatabaseHasTable('orders');
    $this->assertDatabaseHasColumn('orders', 'status');
    $this->assertDatabaseHasIndex('orders', ['status', 'created_at']);
});

it('handles duplicate migration gracefully', function () {
    $this->artisan('migrate')->assertExitCode(0);
    $this->artisan('migrate')->assertExitCode(0); // Second run OK
});
```

## CI/CD Integration

```yaml
# .github/workflows/migrations.yml
name: Database Migrations
on: [push, pull_request]

jobs:
  migrate:
    runs-on: ubuntu-latest
    services:
      mysql:
        image: mysql:8.0
        env:
          MYSQL_ROOT_PASSWORD: password
          MYSQL_DATABASE: test
        ports: [3306:3306]
        options: --health-cmd="mysqladmin ping" --health-interval=10s
    
    steps:
      - uses: actions/checkout@v4
      - uses: shivammathur/setup-php@v2
        with: { php-version: '8.2', extensions: pdo_mysql }
      - run: composer install --no-interaction
      - run: cp .env.testing .env
      - run: php artisan migrate:fresh --seed
      - run: php artisan test
      - run: php artisan migrate:rollback --step=5
      - run: php artisan migrate
```

## Troubleshooting

### Common Issues

| Error | Cause | Fix |
|-------|-------|-----|
| `Foreign key constraint fails` | Referenced data missing | Add data first, disable FK checks temporarily |
| `Lock wait timeout` | Long-running migration | Split into smaller batches, use `chunkById` |
| `Duplicate entry` | Unique constraint violation | Clean data before migration |
| `Column already exists` | Migration already applied | Check `migrations` table, delete row if needed |
| `Table doesn't exist` | Migration order wrong | Fix dependencies, use `$table->foreign()` after both tables exist |