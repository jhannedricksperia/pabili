---
name: concurrency-control
description: Concurrency control patterns - optimistic/pessimistic locking, distributed locks, race condition prevention, and deadlock handling
---

# Concurrency Control Skill

## Purpose
Patterns for preventing race conditions and ensuring data consistency under concurrent access.

## Locking Strategies

### Optimistic Locking (Version Column)
```php
// Migration
$table->unsignedBigInteger('version')->default(1);

// Model
class Product extends Model
{
    protected $fillable = [..., 'version'];
    
    public function updateWithOptimisticLock(array $data): bool
    {
        $maxRetries = 3;
        
        for ($attempt = 1; $attempt <= $maxRetries; $attempt++) {
            $currentVersion = $this->version;
            
            $affected = static::where('id', $this->id)
                ->where('version', $currentVersion)
                ->update(array_merge($data, ['version' => $currentVersion + 1]));
            
            if ($affected > 0) {
                $this->version = $currentVersion + 1;
                return true;
            }
            
            // Reload and retry
            $this->refresh();
        }
        
        throw new OptimisticLockException("Failed to update after {$maxRetries} retries");
    }
}

// Usage
$product = Product::find(123);
$product->updateWithOptimisticLock(['stock_quantity' => 50]);
```

### Pessimistic Locking (SELECT FOR UPDATE)
```php
class InventoryService
{
    public function reserveStock(int $productId, int $quantity): bool
    {
        return DB::transaction(function () use ($productId, $quantity) {
            // Lock the row
            $product = Product::lockForUpdate()->findOrFail($productId);
            
            if ($product->stock_quantity < $quantity) {
                return false;
            }
            
            $product->decrement('stock_quantity', $quantity);
            return true;
        });
    }
    
    // With timeout (PostgreSQL/MySQL 8.0+)
    public function reserveWithTimeout(int $productId, int $quantity, int $timeoutMs = 5000): bool
    {
        return DB::transaction(function () use ($productId, $quantity, $timeoutMs) {
            // SET LOCAL lock_timeout = '5s'; (PostgreSQL)
            // MySQL: innodb_lock_wait_timeout
            
            $product = Product::lockForUpdate()->findOrFail($productId);
            
            if ($product->stock_quantity < $quantity) {
                return false;
            }
            
            $product->decrement('stock_quantity', $quantity);
            return true;
        });
    }
}
```

### Row-Level Locking Patterns
```php
// Shared lock (SELECT ... LOCK IN SHARE MODE)
// Allows concurrent reads, blocks writes
$product = Product::sharedLock()->find($id);

// Exclusive lock (SELECT ... FOR UPDATE)
// Blocks both reads and writes
$product = Product::lockForUpdate()->find($id);

// Skip locked rows (MySQL 8.0+, PostgreSQL)
$products = Product::where('status', 'available')
    ->lockForUpdate()
    ->skipLocked()
    ->limit(10)
    ->get(); // Get available rows without waiting
```

## Distributed Locks

### Redis-Based Distributed Lock
```php
class DistributedLock
{
    public function __construct(
        private Redis $redis,
        private int $defaultTtl = 30, // seconds
    ) {}
    
    public function acquire(string $key, int $ttl = null, string $owner = null): bool
    {
        $owner = $owner ?? uniqid('lock_', true);
        $ttl = $ttl ?? $this->defaultTtl;
        
        // SET key owner NX PX ttl_ms
        $acquired = $this->redis->set(
            "lock:{$key}", 
            $owner, 
            'NX', 
            'PX', 
            $ttl * 1000
        );
        
        if ($acquired) {
            // Store owner for validation on release
            $this->redis->hSet("lock:owners", $key, $owner);
        }
        
        return (bool) $acquired;
    }
    
    public function release(string $key, string $owner = null): bool
    {
        $owner = $owner ?? $this->redis->hGet("lock:owners", $key);
        if (!$owner) return false;
        
        // Lua script: only delete if owner matches
        $script = <<<LUA
            if redis.call("GET", KEYS[1]) == ARGV[1] then
                redis.call("DEL", KEYS[1])
                redis.call("HDEL", "lock:owners", KEYS[1])
                return 1
            else
                return 0
            end
        LUA;
        
        $result = $this->redis->eval($script, 1, "lock:{$key}", $owner);
        return (bool) $result;
    }
    
    public function extend(string $key, int $ttl, string $owner): bool
    {
        $script = <<<LUA
            if redis.call("GET", KEYS[1]) == ARGV[1] then
                return redis.call("PEXPIRE", KEYS[1], ARGV[2])
            else
                return 0
            end
        LUA;
        
        return (bool) $this->redis->eval($script, 1, "lock:{$key}", $owner, $ttl * 1000);
    }
    
    // Context manager pattern
    public function withLock(string $key, callable $callback, int $ttl = 30): mixed
    {
        $owner = uniqid('lock_', true);
        
        if (!$this->acquire($key, $ttl, $owner)) {
            throw new LockAcquisitionException("Could not acquire lock: {$key}");
        }
        
        try {
            return $callback();
        } finally {
            $this->release($key, $owner);
        }
    }
}

// Usage
$lock = new DistributedLock($redis);
$lock->withLock("order:{$orderId}", function () use ($orderId) {
    $order = Order::findOrFail($orderId);
    $order->confirm();
});
```

### Redlock Algorithm (Multi-Redis)
```php
class Redlock
{
    public function __construct(
        private array $redisInstances, // Multiple independent Redis servers
        private int $quorum,           // Majority (n/2 + 1)
        private int $retryDelay = 200, // ms
        private int $retryCount = 3,
    ) {}
    
    public function lock(string $resource, int $ttl): ?Lock
    {
        $startTime = microtime(true);
        $lock = new Lock($resource, uniqid(), $ttl);
        
        for ($attempt = 0; $attempt < $this->retryCount; $attempt++) {
            $acquired = 0;
            
            foreach ($this->redisInstances as $redis) {
                if ($this->acquireOnInstance($redis, $resource, $lock->value, $ttl)) {
                    $acquired++;
                }
            }
            
            $elapsed = (microtime(true) - $startTime) * 1000;
            $validity = $ttl - $elapsed;
            
            if ($acquired >= $this->quorum && $validity > 0) {
                $lock->validity = $validity;
                return $lock;
            }
            
            // Release on all instances
            $this->releaseOnAll($resource, $lock->value);
            
            usleep($this->retryDelay * 1000);
        }
        
        return null;
    }
    
    private function acquireOnInstance(Redis $redis, string $resource, string $value, int $ttl): bool
    {
        return (bool) $redis->set("redlock:{$resource}", $value, 'NX', 'PX', $ttl);
    }
    
    private function releaseOnAll(string $resource, string $value): void
    {
        $script = 'if redis.call("GET", KEYS[1]) == ARGV[1] then return redis.call("DEL", KEYS[1]) else return 0 end';
        
        foreach ($this->redisInstances as $redis) {
            $redis->eval($script, 1, "redlock:{$resource}", $value);
        }
    }
}
```

## Application-Level Patterns

### Idempotency Keys
```php
class IdempotencyService
{
    public function __construct(
        private Redis $redis,
        private int $ttl = 86400, // 24 hours
    ) {}
    
    public function execute(string $idempotencyKey, callable $operation): mixed
    {
        $key = "idempotency:{$idempotencyKey}";
        
        // Check existing result
        $existing = $this->redis->get($key);
        if ($existing) {
            return json_decode($existing, true);
        }
        
        // Try to acquire processing lock
        $lockKey = "{$key}:lock";
        $acquired = $this->redis->set($lockKey, '1', 'NX', 'EX', 30);
        
        if (!$acquired) {
            // Wait for completion
            for ($i = 0; $i < 30; $i++) {
                sleep(1);
                $result = $this->redis->get($key);
                if ($result) return json_decode($result, true);
            }
            throw new \RuntimeException('Idempotent operation timed out');
        }
        
        try {
            $result = $operation();
            $this->redis->setex($key, $this->ttl, json_encode($result));
            return $result;
        } catch (\Throwable $e) {
            // Don't cache failures - allow retry
            throw $e;
        } finally {
            $this->redis->del($lockKey);
        }
    }
}

// Usage in controller
public function charge(ChargeRequest $request, IdempotencyService $idempotency)
{
    $idempotencyKey = $request->header('Idempotency-Key');
    
    return $idempotency->execute($idempotencyKey, function () use ($request) {
        return $this->paymentService->charge($request->validated());
    });
}
```

### Saga Pattern for Distributed Transactions
```php
class OrderSaga
{
    private array $steps = [];
    private array $completedSteps = [];
    
    public function addStep(string $name, callable $execute, callable $compensate): self
    {
        $this->steps[] = compact('name', 'execute', 'compensate');
        return $this;
    }
    
    public function execute(): void
    {
        try {
            foreach ($this->steps as $step) {
                $result = $step['execute']();
                $this->completedSteps[] = ['name' => $step['name'], 'compensate' => $step['compensate'], 'result' => $result];
            }
        } catch (\Throwable $e) {
            $this->compensate();
            throw $e;
        }
    }
    
    private function compensate(): void
    {
        // Execute compensations in reverse order
        foreach (array_reverse($this->completedSteps) as $step) {
            try {
                $step['compensate']($step['result']);
            } catch (\Throwable $e) {
                // Log compensation failure, alert ops
                Log::critical("Compensation failed for {$step['name']}", ['error' => $e]);
            }
        }
    }
}

// Usage
$saga = (new OrderSaga())
    ->addStep('reserve_inventory', 
        fn () => $this->inventory->reserve($order),
        fn ($reservation) => $this->inventory->release($reservation)
    )
    ->addStep('authorize_payment',
        fn () => $this->payment->authorize($order),
        fn ($auth) => $this->payment->void($auth)
    )
    ->addStep('create_shipment',
        fn () => $this->shipping->create($order),
        fn ($shipment) => $this->shipping->cancel($shipment)
    );

$saga->execute();
```

## Deadlock Prevention

### Lock Ordering
```php
// ALWAYS acquire locks in consistent order
class TransferService
{
    public function transfer(int $fromAccount, int $toAccount, Money $amount): void
    {
        // Sort IDs to ensure consistent lock order
        [$first, $second] = $fromAccount < $toAccount 
            ? [$fromAccount, $toAccount] 
            : [$toAccount, $fromAccount];
        
        DB::transaction(function () use ($first, $second, $fromAccount, $toAccount, $amount) {
            // Lock in consistent order
            $account1 = Account::lockForUpdate()->findOrFail($first);
            $account2 = Account::lockForUpdate()->findOrFail($second);
            
            // Now perform transfer
            if ($account1->id === $fromAccount) {
                $account1->decrement('balance', $amount->amount);
                $account2->increment('balance', $amount->amount);
            } else {
                $account2->decrement('balance', $amount->amount);
                $account1->increment('balance', $amount->amount);
            }
        });
    }
}
```

### Deadlock Detection & Retry
```php
class DeadlockRetry
{
    public static function execute(callable $operation, int $maxRetries = 3): mixed
    {
        for ($attempt = 1; $attempt <= $maxRetries; $attempt++) {
            try {
                return DB::transaction($operation);
            } catch (\Illuminate\Database\QueryException $e) {
                if ($e->getCode() === '40001' || // SQLSTATE 40001 = serialization failure
                    str_contains($e->getMessage(), 'deadlock') ||
                    str_contains($e->getMessage(), 'lock wait timeout')) {
                    
                    if ($attempt === $maxRetries) throw $e;
                    
                    // Exponential backoff with jitter
                    $delay = (int) (pow(2, $attempt) * 100 + random_int(0, 100));
                    usleep($delay * 1000);
                    continue;
                }
                throw $e;
            }
        }
    }
}

// Usage
DeadlockRetry::execute(function () {
    $order = Order::lockForUpdate()->find($id);
    $order->confirm();
});
```

## Concurrency Testing

```php
it('handles concurrent stock updates correctly', function () {
    $product = Product::factory()->create(['stock_quantity' => 100]);
    
    $results = collect(range(1, 50))->map(function () use ($product) {
        return Processes::concurrently(function () use ($product) {
            DB::transaction(function () use ($product) {
                $p = Product::lockForUpdate()->find($product->id);
                if ($p->stock_quantity > 0) {
                    $p->decrement('stock_quantity');
                    return true;
                }
                return false;
            });
        });
    })->filter()->count();
    
    // Should have exactly 100 successful decrements
    expect($results)->toBe(100);
    
    $product->refresh();
    expect($product->stock_quantity)->toBe(0);
});

it('prevents double spending with optimistic lock', function () {
    $account = Account::factory()->create(['balance' => 1000]);
    
    $successCount = 0;
    
    Processes::concurrently(function () use ($account, &$successCount) {
        try {
            $account->refresh();
            $account->updateWithOptimisticLock(['balance' => $account->balance - 100]);
            $successCount++;
        } catch (OptimisticLockException) {
            // Expected
        }
    }, 20);
    
    // Only 10 should succeed (1000 / 100)
    expect($successCount)->toBe(10);
});
```