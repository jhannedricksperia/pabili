---
name: database-integrity
description: Database integrity patterns - constraints, transactions, audit trails, soft deletes, and data validation
---

# Database Integrity Skill

## Purpose
Patterns for maintaining data integrity at the database level — constraints, triggers, transactions, audit logging, and validation.

## Constraints

### Check Constraints
```sql
-- PostgreSQL / MySQL 8.0+
ALTER TABLE orders ADD CONSTRAINT chk_total_positive 
    CHECK (total_amount >= 0);

ALTER TABLE products ADD CONSTRAINT chk_price_positive 
    CHECK (price > 0);

ALTER TABLE inventory ADD CONSTRAINT chk_stock_non_negative 
    CHECK (quantity >= 0);

-- Enum-like constraint
ALTER TABLE orders ADD CONSTRAINT chk_status_valid 
    CHECK (status IN ('pending','confirmed','processing','shipped','delivered','cancelled','refunded'));

-- Cross-column constraint
ALTER TABLE orders ADD CONSTRAINT chk_discount_not_exceed_subtotal 
    CHECK (discount_amount <= subtotal);

-- Conditional constraint (partial index in PG, check in MySQL)
-- MySQL: use generated column + check
ALTER TABLE orders ADD COLUMN is_refunded BOOLEAN GENERATED ALWAYS AS (status = 'refunded') STORED;
ALTER TABLE orders ADD CONSTRAINT chk_refund_amount 
    CHECK (NOT is_refunded OR refund_amount > 0);
```

### Foreign Keys
```sql
-- Standard FK with cascade options
ALTER TABLE order_items 
    ADD CONSTRAINT fk_order_items_order 
    FOREIGN KEY (order_id) REFERENCES orders(id) 
    ON DELETE CASCADE;  -- Delete items when order deleted

ALTER TABLE order_items 
    ADD CONSTRAINT fk_order_items_product 
    FOREIGN KEY (product_id) REFERENCES products(id) 
    ON DELETE RESTRICT;  -- Prevent product deletion if referenced

-- Self-referencing
ALTER TABLE categories 
    ADD CONSTRAINT fk_categories_parent 
    FOREIGN KEY (parent_id) REFERENCES categories(id) 
    ON DELETE SET NULL;
```

### Unique Constraints
```sql
-- Composite unique
ALTER TABLE order_items ADD CONSTRAINT uk_order_product_variant 
    UNIQUE (order_id, product_id, variant_id);

-- Partial unique (PostgreSQL)
CREATE UNIQUE INDEX uk_active_email ON users (email) WHERE deleted_at IS NULL;

-- MySQL: unique + where via generated column
ALTER TABLE users ADD COLUMN is_active BOOLEAN GENERATED ALWAYS AS (deleted_at IS NULL) STORED;
CREATE UNIQUE INDEX uk_active_email ON users (email, is_active) WHERE is_active = 1;
```

## Transactions

### ACID Patterns
```sql
-- Explicit transaction
START TRANSACTION;

-- Reserve inventory
UPDATE products SET stock_quantity = stock_quantity - 5 WHERE id = 123 AND stock_quantity >= 5;
-- Check affected rows
-- If 0 rows → insufficient stock

-- Create order
INSERT INTO orders (customer_id, total_amount, status) VALUES (456, 15000, 'pending');
SET @order_id = LAST_INSERT_ID();

-- Create order items
INSERT INTO order_items (order_id, product_id, quantity, unit_price) 
VALUES (@order_id, 123, 5, 3000);

-- Create payment record
INSERT INTO payments (order_id, amount, method, status) VALUES (@order_id, 15000, 'cash', 'pending');

COMMIT;
-- Or ROLLBACK on error
```

### Savepoints (Nested Transactions)
```sql
START TRANSACTION;

SAVEPOINT order_created;

-- Risky operation
INSERT INTO external_webhook_log (...) VALUES (...);
-- If fails:
ROLLBACK TO SAVEPOINT order_created;

COMMIT;
```

### Laravel Transaction Patterns
```php
// DB::transaction with automatic retry
DB::transaction(function () use ($orderData) {
    $order = Order::create($orderData);
    
    foreach ($orderData['items'] as $item) {
        // Lock product row for update
        $product = Product::lockForUpdate()->findOrFail($item['product_id']);
        
        if ($product->stock_quantity < $item['quantity']) {
            throw new InsufficientStockException($product->id);
        }
        
        $product->decrement('stock_quantity', $item['quantity']);
        $order->items()->create($item);
    }
    
    return $order;
}, attempts: 3); // Retry on deadlock

// Manual transaction for complex logic
DB::beginTransaction();
try {
    $order = Order::create(...);
    $this->inventoryService->reserve($order);
    $this->paymentService->authorize($order);
    
    DB::commit();
} catch (\Throwable $e) {
    DB::rollBack();
    throw $e;
}
```

## Soft Deletes

### Implementation
```sql
-- Add deleted_at column
ALTER TABLE orders ADD COLUMN deleted_at TIMESTAMP NULL DEFAULT NULL;
CREATE INDEX idx_orders_deleted_at ON orders (deleted_at);

-- Query only active
SELECT * FROM orders WHERE deleted_at IS NULL;

-- Query including deleted (admin)
SELECT * FROM orders; -- No filter

-- Soft delete
UPDATE orders SET deleted_at = NOW() WHERE id = 123;

-- Restore
UPDATE orders SET deleted_at = NULL WHERE id = 123;

-- Hard delete (purge)
DELETE FROM orders WHERE id = 123;
```

### Laravel Soft Deletes
```php
class Order extends Model
{
    use SoftDeletes;
    
    protected $dates = ['deleted_at'];
    
    // Global scope automatically adds WHERE deleted_at IS NULL
}

// Usage
Order::find(1)->delete(); // Soft delete
Order::withTrashed()->find(1); // Include deleted
Order::onlyTrashed()->get(); // Only deleted
Order::find(1)->restore(); // Restore
Order::find(1)->forceDelete(); // Hard delete
```

## Audit Trail

### Trigger-Based Audit (PostgreSQL)
```sql
-- Audit table
CREATE TABLE order_audit (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL,
    operation CHAR(1) NOT NULL, -- I, U, D
    changed_by BIGINT,
    changed_at TIMESTAMPTZ DEFAULT NOW(),
    old_data JSONB,
    new_data JSONB,
    changed_fields TEXT[]
);

-- Trigger function
CREATE OR REPLACE FUNCTION audit_orders()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO order_audit (order_id, operation, changed_by, new_data)
        VALUES (NEW.id, 'I', current_setting('app.current_user_id', true)::bigint, to_jsonb(NEW));
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO order_audit (order_id, operation, changed_by, old_data, new_data, changed_fields)
        VALUES (NEW.id, 'U', current_setting('app.current_user_id', true)::bigint, 
                to_jsonb(OLD), to_jsonb(NEW),
                ARRAY(SELECT key FROM jsonb_each_text(to_jsonb(NEW)) WHERE value IS DISTINCT FROM (SELECT value FROM jsonb_each_text(to_jsonb(OLD)) WHERE key = jsonb_each_text.key)));
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO order_audit (order_id, operation, changed_by, old_data)
        VALUES (OLD.id, 'D', current_setting('app.current_user_id', true)::bigint, to_jsonb(OLD));
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Attach trigger
CREATE TRIGGER trg_audit_orders
AFTER INSERT OR UPDATE OR DELETE ON orders
FOR EACH ROW EXECUTE FUNCTION audit_orders();
```

### Application-Level Audit (Laravel)
```php
// app/Models/Concerns/HasAuditTrail.php
trait HasAuditTrail
{
    protected static function booted(): void
    {
        static::created(fn ($model) => $model->audit('created'));
        static::updated(fn ($model) => $model->audit('updated'));
        static::deleted(fn ($model) => $model->audit('deleted'));
    }
    
    public function audit(string $operation): void
    {
        $changes = $this->getChanges();
        unset($changes['updated_at'], $changes['created_at']);
        
        if (empty($changes) && $operation !== 'created') return;
        
        AuditLog::create([
            'auditable_type' => static::class,
            'auditable_id' => $this->getKey(),
            'operation' => $operation,
            'user_id' => auth()->id(),
            'old_values' => $operation === 'updated' ? $this->getOriginal() : null,
            'new_values' => $operation !== 'deleted' ? $this->getAttributes() : null,
            'changed_fields' => array_keys($changes),
            'ip_address' => request()->ip(),
            'user_agent' => request()->userAgent(),
        ]);
    }
}

// Usage
class Order extends Model
{
    use HasAuditTrail, SoftDeletes;
}
```

## Data Validation

### Database-Level Validation
```sql
-- Domain types (PostgreSQL)
CREATE DOMAIN positive_integer AS INTEGER CHECK (VALUE > 0);
CREATE DOMAIN percentage AS NUMERIC(5,2) CHECK (VALUE BETWEEN 0 AND 100);
CREATE DOMAIN currency_code AS CHAR(3) CHECK (VALUE ~ '^[A-Z]{3}$');
CREATE DOMAIN email AS TEXT CHECK (VALUE ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

-- Use in tables
ALTER TABLE products ALTER COLUMN price TYPE positive_integer;
ALTER TABLE discounts ALTER COLUMN rate TYPE percentage;
ALTER TABLE orders ALTER COLUMN currency TYPE currency_code;
```

### Application-Level Validation (Laravel)
```php
// Custom validation rules
class ValidSKU implements ValidationRule
{
    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        // Check format
        if (!preg_match('/^[A-Z]{2,4}-\d{4,6}$/', $value)) {
            $fail('The :attribute must be in format XX-12345.');
        }
        
        // Check uniqueness (excluding soft deleted)
        $exists = Product::where('sku', $value)
            ->whereNull('deleted_at')
            ->when(request()->route('product'), fn ($q, $id) => $q->where('id', '!=', $id))
            ->exists();
            
        if ($exists) {
            $fail('The :attribute has already been taken.');
        }
    }
}

// In Request
class StoreProductRequest extends FormRequest
{
    public function rules(): array
    {
        return [
            'sku' => ['required', 'string', new ValidSKU],
            'price' => ['required', 'integer', 'min:1'],
            'cost' => ['required', 'integer', 'min:0', 'lt:price'],
            'stock_quantity' => ['required', 'integer', 'min:0'],
            'reorder_level' => ['nullable', 'integer', 'min:0', 'lte:stock_quantity'],
        ];
    }
}
```

## Referential Integrity Patterns

### Cascade Rules
| Parent Action | Child `ON DELETE` | Use Case |
|---------------|-------------------|----------|
| Delete order | `CASCADE` items | Order items meaningless without order |
| Delete product | `RESTRICT` | Prevent deletion if in orders |
| Delete category | `SET NULL` | Products keep category reference |
| Delete user | `SET NULL` | Orders keep created_by reference |

### Deferred Constraints (PostgreSQL)
```sql
-- Defer FK check to commit time
ALTER TABLE order_items 
    ADD CONSTRAINT fk_order_items_order 
    FOREIGN KEY (order_id) REFERENCES orders(id) 
    DEFERRABLE INITIALLY DEFERRED;

-- In transaction
BEGIN;
INSERT INTO orders (id, ...) VALUES (1, ...);
INSERT INTO order_items (order_id, ...) VALUES (1, ...); -- OK, checked at commit
COMMIT;
```

## Data Quality Checks

### Automated Checks
```sql
-- Orphaned records
SELECT oi.* FROM order_items oi
LEFT JOIN orders o ON oi.order_id = o.id
WHERE o.id IS NULL;

-- Invalid status transitions
SELECT * FROM order_status_log
WHERE (from_status, to_status) NOT IN (
    ('pending','confirmed'), ('confirmed','processing'),
    ('processing','shipped'), ('shipped','delivered'),
    ('pending','cancelled'), ('confirmed','cancelled'),
    ('delivered','refunded')
);

-- Negative balances
SELECT * FROM accounts WHERE balance < 0;

-- Duplicate unique fields
SELECT email, COUNT(*) FROM users GROUP BY email HAVING COUNT(*) > 1;
```

### Laravel Scheduled Checks
```php
// app/Console/Kernel.php
$schedule->call(function () {
    $issues = [];
    
    // Check orphans
    $orphans = OrderItem::whereDoesntHave('order')->count();
    if ($orphans > 0) $issues[] = "$orphans orphaned order items";
    
    // Check negative inventory
    $negative = Product::where('stock_quantity', '<', 0)->count();
    if ($negative > 0) $issues[] = "$negative products with negative stock";
    
    if (!empty($issues)) {
        Notification::route('slack', config('slack.alerts_webhook'))
            ->notify(new DataIntegrityAlert($issues));
    }
})->dailyAt('03:00');
```