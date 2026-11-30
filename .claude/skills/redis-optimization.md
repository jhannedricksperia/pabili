---
name: redis-optimization
description: Redis performance tuning, data structures, caching patterns, session management, and scaling strategies
---

# Redis Optimization Skill

## Purpose
Best practices for using Redis effectively — data structures, caching strategies, memory optimization, clustering, and performance tuning.

## Data Structure Selection

### Choose the Right Structure
| Use Case | Structure | Commands |
|----------|-----------|----------|
| Simple cache (key-value) | String | `SET`, `GET`, `MGET`, `SETEX` |
| User sessions | Hash | `HSET`, `HGETALL`, `HINCRBY` |
| Rate limiting counters | String + EXPIRE | `INCR`, `EXPIRE`, `GET` |
| Leaderboards/rankings | Sorted Set | `ZADD`, `ZRANK`, `ZRANGE`, `ZREVRANGE` |
| Shopping cart | Hash | `HSET`, `HDEL`, `HGETALL` |
| Queue/Job processing | List | `LPUSH`, `RPOP`, `BLPOP` |
| Unique visitors (analytics) | HyperLogLog | `PFADD`, `PFCOUNT` |
| Real-time presence | Set | `SADD`, `SREM`, `SMEMBERS` |
| Pub/Sub notifications | Pub/Sub | `PUBLISH`, `SUBSCRIBE` |
| Geospatial (nearby stores) | Geo | `GEOADD`, `GEORADIUS` |
| Time-series (metrics) | Streams | `XADD`, `XREAD`, `XRANGE` |

### String Optimization
```php
// ❌ Bad: Multiple round trips
$redis->set('user:1:name', 'John');
$redis->set('user:1:email', 'john@example.com');
$redis->set('user:1:phone', '+639123456789');

// ✅ Good: Single Hash
$redis->hset('user:1', [
    'name' => 'John',
    'email' => 'john@example.com',
    'phone' => '+639123456789',
]);

// ✅ Good: Pipeline for bulk
$redis->pipeline(function ($pipe) {
    foreach ($users as $user) {
        $pipe->hset("user:{$user->id}", $user->toArray());
    }
});
```

## Caching Patterns

### Cache-Aside (Lazy Loading)
```php
class ProductCache
{
    public function __construct(
        private Redis $redis,
        private ProductRepository $repository,
        private int $ttl = 3600,
    ) {}
    
    public function get(string $id): ?Product
    {
        // 1. Try cache
        $cached = $this->redis->get("product:{$id}");
        if ($cached) {
            return Product::fromJson($cached);
        }
        
        // 2. Load from DB
        $product = $this->repository->find($id);
        if (!$product) {
            // Cache negative result (short TTL)
            $this->redis->setex("product:{$id}:null", 300, '1');
            return null;
        }
        
        // 3. Store in cache
        $this->redis->setex("product:{$id}", $this->ttl, $product->toJson());
        return $product;
    }
    
    public function invalidate(string $id): void
    {
        $this->redis->del("product:{$id}", "product:{$id}:null");
    }
}
```

### Write-Through
```php
class WriteThroughCache
{
    public function update(string $id, array $data): Product
    {
        // 1. Update DB
        $product = $this->repository->update($id, $data);
        
        // 2. Update cache immediately
        $this->redis->setex("product:{$id}", $this->ttl, $product->toJson());
        
        return $product;
    }
}
```

### Write-Behind (Write-Back)
```php
// For high-write scenarios - async cache update
class WriteBehindCache
{
    public function update(string $id, array $data): void
    {
        // 1. Write to cache immediately (dirty flag)
        $this->redis->hset("product:dirty:{$id}", $data);
        $this->redis->expire("product:dirty:{$id}", 86400);
        
        // 2. Queue DB write
        $this->queue->push(UpdateProductJob::class, ['id' => $id, 'data' => $data]);
    }
    
    // Background worker flushes to DB
    public function flush(string $id): void
    {
        $data = $this->redis->hgetall("product:dirty:{$id}");
        if ($data) {
            $this->repository->update($id, $data);
            $this->redis->del("product:dirty:{$id}");
            $this->redis->setex("product:{$id}", $this->ttl, json_encode($data));
        }
    }
}
```

### Cache Stampede Prevention
```php
class StampedeProtection
{
    public function get(string $key, callable $loader, int $ttl = 3600): mixed
    {
        $value = $this->redis->get($key);
        if ($value !== false) {
            return json_decode($value, true);
        }
        
        // Try to acquire lock
        $lockKey = "lock:{$key}";
        $acquired = $this->redis->set($lockKey, '1', 'NX', 'EX', 10);
        
        if ($acquired) {
            try {
                $value = $loader();
                $this->redis->setex($key, $ttl, json_encode($value));
                return $value;
            } finally {
                $this->redis->del($lockKey);
            }
        }
        
        // Wait for lock holder to populate cache
        for ($i = 0; $i < 50; $i++) { // 50 * 20ms = 1s max wait
            usleep(20000);
            $value = $this->redis->get($key);
            if ($value !== false) {
                return json_decode($value, true);
            }
        }
        
        // Fallback: stale data or loader
        return $this->redis->get("{$key}:stale") 
            ? json_decode($this->redis->get("{$key}:stale"), true)
            : $loader();
    }
}
```

### Probabilistic Early Expiration
```php
class ProbabilisticCache
{
    public function get(string $key, callable $loader, int $ttl = 3600): mixed
    {
        $data = $this->redis->get($key);
        if (!$data) return $loader();
        
        $entry = json_decode($data, true);
        $age = time() - $entry['cached_at'];
        $remaining = $entry['ttl'] - $age;
        
        // Probabilistic refresh: 1/(remaining/ttl) chance
        if ($remaining < $ttl * 0.1 && mt_rand(1, $ttl / $remaining) === 1) {
            // Async refresh
            $this->queue->push(RefreshCacheJob::class, ['key' => $key, 'loader' => $loader]);
        }
        
        return $entry['value'];
    }
}
```

## Session Management

### Laravel Session Driver Config
```php
// config/session.php
return [
    'driver' => 'redis',
    'connection' => 'sessions',
    'prefix' => 'session:',
    'expire_on_close' => false,
    'encrypt' => true,
    'lottery' => [2, 100], // GC probability
    
    // Redis-specific
    'redis' => [
        'host' => env('REDIS_HOST', '127.0.0.1'),
        'port' => env('REDIS_PORT', 6379),
        'database' => env('REDIS_DB_SESSIONS', 2),
        'password' => env('REDIS_PASSWORD'),
        'persistent' => true,
        'timeout' => 1.0,
        'read_timeout' => 1.0,
    ],
];

// For high traffic: separate Redis instance for sessions
// config/database.php
'redis' => [
    'client' => 'phpredis',
    'default' => [...],
    'cache' => [...],
    'sessions' => [
        'url' => env('REDIS_SESSIONS_URL'),
        'prefix' => 'session:',
    ],
],
```

### Custom Session Handler (Advanced)
```php
class OptimizedSessionHandler implements SessionHandlerInterface
{
    public function __construct(
        private Redis $redis,
        private int $ttl = 7200,
    ) {}
    
    public function read(string $id): string|false
    {
        $key = "sess:{$id}";
        $data = $this->redis->get($key);
        
        if ($data) {
            // Extend TTL on read (sliding expiration)
            $this->redis->expire($key, $this->ttl);
            return $data;
        }
        return '';
    }
    
    public function write(string $id, string $data): bool
    {
        return $this->redis->setex("sess:{$id}", $this->ttl, $data);
    }
    
    public function destroy(string $id): bool
    {
        return $this->redis->del("sess:{$id}") > 0;
    }
    
    public function gc(int $maxLifetime): int|false
    {
        // Redis handles expiry automatically
        return 0;
    }
}
```

## Rate Limiting with Redis

### Sliding Window Log
```php
class SlidingWindowRateLimiter
{
    public function __construct(private Redis $redis) {}
    
    public function allow(string $key, int $limit, int $windowMs): bool
    {
        $now = microtime(true) * 1000;
        $windowStart = $now - $windowMs;
        $redisKey = "ratelimit:{$key}";
        
        $script = <<<LUA
            local key = KEYS[1]
            local now = tonumber(ARGV[1])
            local window_start = tonumber(ARGV[2])
            local limit = tonumber(ARGV[3])
            local window_ms = tonumber(ARGV[4])
            
            -- Remove expired entries
            redis.call('ZREMRANGEBYSCORE', key, '-inf', window_start)
            
            -- Count current requests
            local count = redis.call('ZCARD', key)
            
            if count < limit then
                -- Add current request
                redis.call('ZADD', key, now, now .. '-' .. math.random())
                redis.call('PEXPIRE', key, window_ms)
                return {1, limit - count - 1}
            else
                -- Get oldest entry for retry-after
                local oldest = redis.call('ZRANGE', key, 0, 0, 'WITHSCORES')
                local retry_after = 0
                if #oldest > 0 then
                    retry_after = (oldest[2] + window_ms - now) / 1000
                end
                return {0, math.ceil(retry_after)}
            end
        LUA;
        
        $result = $this->redis->eval($script, 1, $redisKey, $now, $windowStart, $limit, $windowMs);
        
        return [
            'allowed' => (bool) $result[0],
            'remaining' => (int) $result[1],
            'retry_after' => (int) $result[2] ?? 0,
        ];
    }
}
```

### Token Bucket (for smooth rate limiting)
```php
class TokenBucketRateLimiter
{
    public function consume(string $key, int $capacity, float $refillRate): bool
    {
        $redisKey = "tokenbucket:{$key}";
        
        $script = <<<LUA
            local key = KEYS[1]
            local capacity = tonumber(ARGV[1])
            local refill_rate = tonumber(ARGV[2])
            local now = tonumber(ARGV[3])
            
            local bucket = redis.call('HMGET', key, 'tokens', 'last_refill')
            local tokens = tonumber(bucket[1]) or capacity
            local last_refill = tonumber(bucket[2]) or now
            
            -- Refill tokens
            local elapsed = now - last_refill
            tokens = math.min(capacity, tokens + elapsed * refill_rate)
            
            local allowed = false
            if tokens >= 1 then
                tokens = tokens - 1
                allowed = true
            end
            
            redis.call('HMSET', key, 'tokens', tokens, 'last_refill', now)
            redis.call('EXPIRE', key, math.ceil(capacity / refill_rate) + 1)
            
            return {allowed and 1 or 0, tokens}
        LUA;
        
        $result = $this->redis->eval($script, 1, $redisKey, $capacity, $refillRate, microtime(true));
        return (bool) $result[0];
    }
}
```

## Memory Optimization

### Key Design
```php
// ❌ Bad: Long keys
$redis->set('product:category:electronics:brand:apple:model:iphone15:color:blue:storage:128:price', 50000);

// ✅ Good: Short keys with namespace
$redis->set('p:cat:elec:brd:apl:mdl:ip15:col:blu:sto:128:prc', 50000);

// ✅ Better: Hash for related data
$redis->hset('product:iphone15:blue:128', [
    'price' => 50000,
    'stock' => 100,
    'sku' => 'IP15-BLU-128',
]);
```

### Memory Policies
```bash
# redis.conf
# For cache: evict least recently used
maxmemory-policy allkeys-lru

# For sessions: evict volatile (with TTL) LRU
maxmemory-policy volatile-lru

# For mixed: LFU (least frequently used)
maxmemory-policy allkeys-lfu

# Disable persistence for pure cache
save ""
appendonly no
```

### Memory Analysis
```bash
# Check memory usage
redis-cli INFO memory

# Big keys analysis
redis-cli --bigkeys

# Memory doctor
redis-cli --memkeys

# Scan for large keys
redis-cli --scan --pattern "session:*" | xargs -I {} redis-cli MEMORY USAGE {}
```

### Compression
```php
class CompressedCache
{
    public function set(string $key, mixed $value, int $ttl): bool
    {
        $serialized = serialize($value);
        $compressed = gzcompress($serialized, 6); // Level 6 = good balance
        
        // Only compress if beneficial (>20% reduction)
        if (strlen($compressed) < strlen($serialized) * 0.8) {
            return $this->redis->setex($key, $ttl, $compressed);
        }
        
        return $this->redis->setex($key, $ttl, $serialized);
    }
    
    public function get(string $key): mixed
    {
        $data = $this->redis->get($key);
        if (!$data) return null;
        
        // Try uncompress first
        $uncompressed = @gzuncompress($data);
        if ($uncompressed !== false) {
            return unserialize($uncompressed);
        }
        
        return unserialize($data);
    }
}
```

## Redis Cluster

### Cluster Mode
```php
// config/database.php
'redis' => [
    'client' => 'phpredis',
    'clusters' => [
        'default' => [
            [
                'host' => 'redis-node-1',
                'port' => 6379,
            ],
            [
                'host' => 'redis-node-2',
                'port' => 6379,
            ],
            [
                'host' => 'redis-node-3',
                'port' => 6379,
            ],
        ],
    ],
    'options' => [
        'cluster' => 'redis',
        'prefix' => 'app:',
        'read_from_replicas' => true,
    ],
],
```

### Key Hashing (Same Slot)
```php
// Keys with {tag} go to same slot
$redis->set('user:{123}:profile', ...);  // Slot for "123"
$redis->set('user:{123}:orders', ...);   // Same slot!
$redis->set('user:{123}:cart', ...);     // Same slot!

// Use this for MGET/MSET across related keys
$redis->mget(['user:{123}:profile', 'user:{123}:orders']);
```

## Pipelines & Transactions

### Pipeline (Batch Commands)
```php
// ❌ Bad: N round trips
foreach ($products as $product) {
    $redis->setex("product:{$product->id}", 3600, $product->toJson());
}

// ✅ Good: 1 round trip
$redis->pipeline(function ($pipe) use ($products) {
    foreach ($products as $product) {
        $pipe->setex("product:{$product->id}", 3600, $product->toJson());
    }
});

// ✅ With results
$results = $redis->pipeline(function ($pipe) use ($ids) {
    foreach ($ids as $id) {
        $pipe->get("product:{$id}");
    }
});
// $results contains all values
```

### Transaction (MULTI/EXEC)
```php
// Atomic operations
$redis->multi(function ($tx) {
    $tx->incr('counter');
    $tx->hincrby('stats', 'api_calls', 1);
    $tx->zadd('leaderboard', $score, $userId);
});

// With WATCH (optimistic locking)
$redis->watch('inventory:product:123');
$stock = (int) $redis->get('inventory:product:123');

if ($stock > 0) {
    $redis->multi(function ($tx) {
        $tx->decr('inventory:product:123');
        $tx->hincrby('sales', 'product:123', 1);
    });
    // If another client modified, EXEC fails, returns null
}
```

## Lua Scripts (Atomic Operations)

### Register Scripts
```php
// Pre-load scripts for performance
class RedisScripts
{
    public const RATE_LIMIT = <<<LUA
        local key = KEYS[1]
        local limit = tonumber(ARGV[1])
        local window = tonumber(ARGV[2])
        local now = tonumber(ARGV[3])
        -- ... implementation
    LUA;
    
    public const DISTRIBUTED_LOCK = <<<LUA
        if redis.call('SET', KEYS[1], ARGV[1], 'NX', 'PX', ARGV[2]) then
            return 1
        else
            return 0
        end
    LUA;
    
    public const RELEASE_LOCK = <<<LUA
        if redis.call('GET', KEYS[1]) == ARGV[1] then
            return redis.call('DEL', KEYS[1])
        else
            return 0
        end
    LUA;
}

// Usage
$sha = $this->redis->script('LOAD', self::RATE_LIMIT);
$this->redis->evalsha($sha, 1, $key, $limit, $window, $now);
```

## Monitoring & Debugging

### Key Metrics to Watch
```bash
# INFO command sections
redis-cli INFO memory      # used_memory, used_memory_peak, mem_fragmentation_ratio
redis-cli INFO stats       # total_commands_processed, keyspace_hits, keyspace_misses
redis-cli INFO replication # role, connected_slaves, master_link_status
redis-cli INFO cpu         # used_cpu_sys, used_cpu_user
redis-cli INFO persistence # rdb_changes_since_last_save, aof_current_size
```

### Slow Log
```bash
# Configure
CONFIG SET slowlog-log-slower-than 10000  # 10ms
CONFIG SET slowlog-max-len 128

# View
SLOWLOG GET 10
SLOWLOG LEN
SLOWLOG RESET
```

### Latency Monitoring
```bash
# Enable
CONFIG SET latency-monitor-threshold 100  # 100ms

# View
LATENCY LATEST
LATENCY HISTORY command
LATENCY RESET
```

### Redis CLI Helpers
```bash
# Monitor commands in real-time
redis-cli MONITOR

# Latency test
redis-cli --latency -h host -p 6379

# Intrinsic latency
redis-cli --intrinsic-latency 10

# Scan keys without blocking
redis-cli --scan --pattern "session:*" --count 1000
```

## Troubleshooting

### Common Issues

| Symptom | Cause | Solution |
|---------|-------|----------|
| High memory | Large keys, no TTL, fragmentation | `MEMORY USAGE`, add TTL, `MEMORY PURGE` |
| High CPU | Slow commands (KEYS, SMEMBERS) | Use SCAN, optimize data structures |
| Connection errors | Max clients reached | Increase `maxclients`, use connection pooling |
| Replication lag | Slow replica, network | Check replica `INFO replication`, network |
| AOF rewrite blocks | Large AOF | `BGREWRITEAOF`, tune `auto-aof-rewrite-percentage` |

### Connection Pooling (PHP)
```php
// phpredis persistent connections
$redis = new Redis();
$redis->pconnect('127.0.0.1', 6379, 2.5, 'persistent_id_1');

// Laravel config
'redis' => [
    'client' => 'phpredis',
    'default' => [
        'host' => '127.0.0.1',
        'port' => 6379,
        'persistent' => true,
        'persistent_id' => 'laravel_main',
    ],
],
```

### Health Checks
```php
class RedisHealthCheck
{
    public function check(): array
    {
        $start = microtime(true);
        
        try {
            $ping = $this->redis->ping();
            $latency = (microtime(true) - $start) * 1000;
            
            $info = $this->redis->info('memory');
            $usedMemory = $info['used_memory_human'] ?? 'unknown';
            $fragmentation = $info['mem_fragmentation_ratio'] ?? 0;
            
            $stats = $this->redis->info('stats');
            $hitRate = $stats['keyspace_hits'] / max(1, $stats['keyspace_hits'] + $stats['keyspace_misses']);
            
            return [
                'status' => 'healthy',
                'ping' => $ping,
                'latency_ms' => round($latency, 2),
                'memory' => $usedMemory,
                'fragmentation_ratio' => round($fragmentation, 2),
                'hit_rate' => round($hitRate * 100, 1) . '%',
            ];
        } catch (\Throwable $e) {
            return [
                'status' => 'unhealthy',
                'error' => $e->getMessage(),
            ];
        }
    }
}
```