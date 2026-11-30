---
name: performance-testing
description: Performance testing patterns - load testing, stress testing, benchmarking, profiling, and performance budgets
---

# Performance Testing Skill

## Purpose
Complete performance testing implementation - load testing with k6/Gatling, stress testing, benchmarking, profiling, and performance budgets for POS/retail applications.

## Load Testing with k6

### Installation & Setup
```bash
# Install k6
# macOS: brew install k6
# Linux: sudo apt-get install k6
# Windows: choco install k6

# Or run via Docker
docker pull grafana/k6
```

### Basic Load Test
```javascript
// tests/load/pos-load-test.js
import http from 'k6/http';
import { check, sleep, group } from 'k6';
import { Rate, Trend, Counter } from 'k6/metrics';

// Custom metrics
const errorRate = new Rate('errors');
const posLatency = new Trend('pos_latency');
const apiLatency = new Trend('api_latency');
const saleCompleted = new Counter('sales_completed');

export const options = {
  stages: [
    { duration: '2m', target: 10 },   // Ramp up
    { duration: '5m', target: 50 },   // Steady state
    { duration: '2m', target: 100 },  // Stress
    { duration: '5m', target: 100 },  // Peak
    { duration: '2m', target: 0 },    // Ramp down
  ],
  thresholds: {
    http_req_duration: ['p(95)<500', 'p(99)<1000'],
    http_req_failed: ['rate<0.01'],
    errors: ['rate<0.05'],
    pos_latency: ['p(95)<300'],
    api_latency: ['p(95)<200'],
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8000';
const API_TOKEN = __ENV.API_TOKEN;

function getHeaders() {
  return {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    ...(API_TOKEN && { 'Authorization': `Bearer ${API_TOKEN}` }),
  };
}

export default function () {
  const userId = __VU;
  
  group('Login', () => {
    const loginRes = http.post(`${BASE_URL}/api/login`, JSON.stringify({
      email: `loadtest${userId}@test.com`,
      password: 'password123',
    }), { headers: getHeaders() });
    
    check(loginRes, {
      'login status 200': (r) => r.status === 200,
      'has token': (r) => r.json('token') !== undefined,
    }) || errorRate.add(1);
    
    const token = loginRes.json('token');
    
    group('POS Operations', () => {
      // Open POS
      const posStart = Date.now();
      const posRes = http.get(`${BASE_URL}/pos`, { 
        headers: { ...getHeaders(), 'Authorization': `Bearer ${token}` } 
      });
      posLatency.add(Date.now() - posStart);
      
      check(posRes, {
        'pos loads': (r) => r.status === 200,
      }) || errorRate.add(1);
      
      // Add products to cart (simulate API calls)
      for (let i = 0; i < 3; i++) {
        const addStart = Date.now();
        const addRes = http.post(`${BASE_URL}/api/pos/cart`, JSON.stringify({
          product_id: Math.floor(Math.random() * 100) + 1,
          quantity: 1,
        }), { headers: { ...getHeaders(), 'Authorization': `Bearer ${token}` } });
        
        apiLatency.add(Date.now() - addStart);
        check(addRes, { 'add to cart ok': (r) => r.status === 200 }) || errorRate.add(1);
      }
      
      // Complete sale
      const saleStart = Date.now();
      const saleRes = http.post(`${BASE_URL}/api/sales`, JSON.stringify({
        items: [
          { product_id: 1, quantity: 2, unit_price: 2500 },
          { product_id: 2, quantity: 1, unit_price: 1500 },
        ],
        payment: { type: 'cash', amount: 7280 },
      }), { headers: { ...getHeaders(), 'Authorization': `Bearer ${token}` } });
      
      posLatency.add(Date.now() - saleStart);
      
      if (check(saleRes, { 'sale completed': (r) => r.status === 200 })) {
        saleCompleted.add(1);
      } else {
        errorRate.add(1);
      }
    });
    
    group('Inventory Check', () => {
      const invRes = http.get(`${BASE_URL}/api/products?low_stock=true`, {
        headers: { ...getHeaders(), 'Authorization': `Bearer ${token}` },
      });
      check(invRes, { 'inventory ok': (r) => r.status === 200 }) || errorRate.add(1);
    });
  });
  
  sleep(Math.random() * 3 + 1); // Think time 1-4s
}

export function handleSummary(data) {
  return {
    'stdout': textSummary(data, { indent: ' ', enableColors: true }),
    'summary.json': JSON.stringify(data),
    'summary.html': htmlReport(data),
  };
}
```

### Spike Test
```javascript
// tests/load/spike-test.js
export const options = {
  stages: [
    { duration: '30s', target: 10 },
    { duration: '1m', target: 500 },  // Sudden spike
    { duration: '2m', target: 500 },
    { duration: '30s', target: 10 },
  ],
  thresholds: {
    http_req_duration: ['p(99)<2000'],
    http_req_failed: ['rate<0.05'],
  },
};

// Run: k6 run --env BASE_URL=https://staging.pos.com spike-test.js
```

### Soak Test
```javascript
// tests/load/soak-test.js
export const options = {
  stages: [
    { duration: '10m', target: 50 },
    { duration: '2h', target: 50 },   // Long duration
    { duration: '10m', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<1000'],
    http_req_failed: ['rate<0.01'],
    // Memory leak detection
    'checks{name:memory_stable}': ['rate>0.99'],
  },
};
```

## Database Load Testing

### k6 with Database
```javascript
// tests/load/db-load-test.js
import http from 'k6/http';
import { check } from 'k6';
import { SharedArray } from 'k6/data';

// Pre-load test data
const products = new SharedArray('products', function() {
  // Fetch product IDs from API
  const res = http.get('http://localhost:8000/api/products?limit=1000');
  return JSON.parse(res.body).data.map(p => p.id);
});

export const options = {
  vus: 20,
  duration: '5m',
  thresholds: {
    'db_query_duration': ['p(95)<100'],
  },
};

export default function() {
  const productId = products[Math.floor(Math.random() * products.length)];
  
  // Simulate concurrent inventory updates
  const res = http.post('http://localhost:8000/api/inventory/reserve', JSON.stringify({
    product_id: productId,
    quantity: 1,
    sale_id: `load-test-${__VU}-${__ITER}`,
  }), { headers: { 'Content-Type': 'application/json' } });
  
  check(res, { 'reserve ok': (r) => r.status === 200 || r.status === 409 });
}
```

## Frontend Performance

### Lighthouse CI
```yaml
# .github/workflows/lighthouse.yml
name: Lighthouse CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  lighthouse:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: '20'
      
      - name: Install Dependencies
        run: npm ci
      
      - name: Build
        run: npm run build
      
      - name: Start Preview Server
        run: npx serve -s dist -l 3000 &
      
      - name: Run Lighthouse CI
        uses: treosh/lighthouse-ci-action@v11
        with:
          urls: |
            http://localhost:3000
            http://localhost:3000/pos
            http://localhost:3000/dashboard
          budgetPath: ./lighthouse-budget.json
          uploadArtifacts: true
```

### Performance Budget
```json
// lighthouse-budget.json
{
  "ci": {
    "collect": {
      "numberOfRuns": 3,
      "startServerCommand": "npm run preview",
      "url": [
        "http://localhost:3000",
        "http://localhost:3000/pos",
        "http://localhost:3000/dashboard"
      ]
    },
    "assert": {
      "assertions": {
        "categories:performance": ["error", {"minScore": 0.9}],
        "categories:accessibility": ["error", {"minScore": 0.95}],
        "categories:best-practices": ["error", {"minScore": 0.9}],
        "categories:seo": ["warn", {"minScore": 0.8}],
        
        "first-contentful-paint": ["error", {"maxNumericValue": 1800}],
        "largest-contentful-paint": ["error", {"maxNumericValue": 2500}],
        "first-input-delay": ["error", {"maxNumericValue": 100}],
        "cumulative-layout-shift": ["error", {"maxNumericValue": 0.1}],
        "total-blocking-time": ["error", {"maxNumericValue": 300}],
        "speed-index": ["error", {"maxNumericValue": 3000}],
        
        "resource-summary:script:size": ["warn", {"maxNumericValue": 200000}],
        "resource-summary:css:size": ["warn", {"maxNumericValue": 100000}],
        "resource-summary:image:size": ["warn", {"maxNumericValue": 500000}],
        "resource-summary:font:size": ["warn", {"maxNumericValue": 150000}],
        "resource-summary:third-party:size": ["warn", {"maxNumericValue": 100000}],
      }
    }
  }
}
```

### Web Vitals Monitoring
```typescript
// resources/js/performance/web-vitals.ts
import { onCLS, onFID, onFCP, onLCP, onTTFB, Metric } from 'web-vitals';

interface WebVitalMetric {
  name: string;
  value: number;
  rating: 'good' | 'needs-improvement' | 'poor';
  delta: number;
  id: string;
  page: string;
}

function sendToAnalytics(metric: Metric) {
  const body: WebVitalMetric = {
    name: metric.name,
    value: metric.value,
    rating: metric.rating,
    delta: metric.delta,
    id: metric.id,
    page: window.location.pathname,
  };
  
  // Send to your analytics endpoint
  navigator.sendBeacon('/api/telemetry/web-vitals', JSON.stringify(body));
  
  // Also log to console in development
  if (process.env.NODE_ENV === 'development') {
    console.log('[Web Vital]', body);
  }
}

onCLS(sendToAnalytics);
onFID(sendToAnalytics);
onFCP(sendToAnalytics);
onLCP(sendToAnalytics);
onTTFB(sendToAnalytics);
```

## PHP Performance Profiling

### Blackfire Integration
```yaml
# .blackfire.yaml
blackfire:
  player: blackfire-player
  endpoint: https://blackfire.io
  # Or self-hosted: https://your-blackfire-server

# .blackfire.ini (PHP config)
; blackfire.ini
extension=blackfire.so
blackfire.agent_socket=unix:///var/run/blackfire/agent.sock
blackfire.server_id=YOUR_SERVER_ID
blackfire.server_token=YOUR_SERVER_TOKEN
```

```php
// profiling/BlackfireProfiler.php
class BlackfireProfiler
{
    public static function profile(string $name, callable $callback): mixed
    {
        if (!extension_loaded('blackfire')) {
            return $callback();
        }
        
        $probe = \BlackfireProbe::getInstance();
        $probe->enable();
        
        try {
            $result = $callback();
            $probe->end($name);
            return $result;
        } catch (\Throwable $e) {
            $probe->end($name . '_error');
            throw $e;
        }
    }
}

// Usage
$result = BlackfireProfiler::profile('sale_calculation', function () {
    return $saleService->calculateTotal($sale);
});
```

### XHProf Profiling
```php
// profiling/XhprofProfiler.php
class XhprofProfiler
{
    public static function profile(string $name, callable $callback): mixed
    {
        if (!extension_loaded('xhprof')) {
            return $callback();
        }
        
        xhprof_enable(XHPROF_FLAGS_CPU | XHPROF_FLAGS_MEMORY);
        
        try {
            return $callback();
        } finally {
            $data = xhprof_disable();
            self::save($name, $data);
        }
    }
    
    private static function save(string $name, array $data): void
    {
        $dir = storage_path('profiling');
        if (!is_dir($dir)) mkdir($dir, 0755, true);
        
        $file = $dir . "/{$name}_" . date('Ymd_His') . "_" . uniqid() . ".xhprof";
        file_put_contents($file, serialize($data));
    }
}
```

### Laravel Telescope (Development)
```php
// config/telescope.php
'watchers' => [
    Watchers\CacheWatcher::class => [
        'enabled' => true,
    ],
    Watchers\CommandWatcher::class => [
        'enabled' => true,
    ],
    Watchers\DumpWatcher::class => [
        'enabled' => true,
    ],
    Watchers\EventWatcher::class => [
        'enabled' => true,
    ],
    Watchers\ExceptionWatcher::class => [
        'enabled' => true,
    ],
    Watchers\GateWatcher::class => [
        'enabled' => true,
    ],
    Watchers\HttpClientWatcher::class => [
        'enabled' => true,
    ],
    Watchers\JobWatcher::class => [
        'enabled' => true,
    ],
    Watchers\LogWatcher::class => [
        'enabled' => true,
    ],
    Watchers\MailWatcher::class => [
        'enabled' => true,
    ],
    Watchers\ModelWatcher::class => [
        'enabled' => true,
        'hydrate' => true,
    ],
    Watchers\NotificationWatcher::class => [
        'enabled' => true,
    ],
    Watchers\QueryWatcher::class => [
        'enabled' => true,
        'slow' => 100, // ms
    ],
    Watchers\RedisWatcher::class => [
        'enabled' => true,
    ],
    Watchers\RequestWatcher::class => [
        'enabled' => true,
        'size_limit' => 100, // kb
    ],
    Watchers\ScheduleWatcher::class => [
        'enabled' => true,
    ],
    Watchers\ViewWatcher::class => [
        'enabled' => true,
    ],
],
```

## Database Performance Testing

### Query Benchmarking
```php
// tests/Performance/DatabaseBenchmarkTest.php
class DatabaseBenchmarkTest extends TestCase
{
    public function test_sale_query_performance(): void
    {
        // Seed 100k sales
        Sale::factory()->count(100000)->create();
        
        $this->assertDatabaseQueryCount(1, function () {
            $sales = Sale::with('items.product')
                ->where('created_at', '>=', now()->subMonth())
                ->latest()
                ->take(50)
                ->get();
        });
    }
    
    public function test_inventory_lookup_performance(): void
    {
        Product::factory()->count(50000)->create();
        
        $start = microtime(true);
        
        for ($i = 0; $i < 1000; $i++) {
            Product::where('barcode', 'LIKE', '48000123456%')
                ->first();
        }
        
        $time = microtime(true) - $start;
        $this->assertLessThan(1.0, $time, '1000 lookups should complete under 1 second');
    }
}
```

### Index Analysis
```sql
-- Find missing indexes
SELECT 
    t.table_name,
    t.table_rows,
    ROUND(((t.data_length + t.index_length) / 1024 / 1024), 2) AS size_mb
FROM information_schema.tables t
WHERE t.table_schema = 'pabili'
ORDER BY t.table_rows DESC;

-- Analyze slow queries
SELECT 
    query_time,
    lock_time,
    rows_sent,
    rows_examined,
    sql_text
FROM mysql.slow_log
WHERE start_time > DATE_SUB(NOW(), INTERVAL 1 DAY)
ORDER BY query_time DESC
LIMIT 20;

-- Check index usage
SELECT 
    object_schema,
    object_name,
    index_name,
    count_read,
    count_write,
    count_fetch,
    sum_timer_wait/1000000000000 as total_latency_sec
FROM performance_schema.table_io_waits_summary_by_index_usage
WHERE object_schema = 'pabili'
AND index_name IS NOT NULL
ORDER BY sum_timer_wait DESC;
```

## CI/CD Performance Gates

### GitHub Actions Performance Check
```yaml
# .github/workflows/performance.yml
name: Performance Tests

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  schedule:
    - cron: '0 3 * * 0'  # Weekly

jobs:
  k6-load-test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Run k6 Load Test
        uses: grafana/k6-action@v0.2
        with:
          filename: tests/load/pos-load-test.js
          env: |
            BASE_URL=${{ secrets.STAGING_URL }}
            API_TOKEN=${{ secrets.LOAD_TEST_TOKEN }}
        # Fail if thresholds not met
      
      - name: Upload Results
        uses: actions/upload-artifact@v3
        if: always()
        with:
          name: k6-results
          path: summary.json

  lighthouse:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: '20'
      - run: npm ci && npm run build
      - uses: treosh/lighthouse-ci-action@v11
        with:
          urls: ${{ secrets.STAGING_URL }}
          budgetPath: ./lighthouse-budget.json

  phpstan-performance:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
      - run: composer install --no-progress
      - run: ./vendor/bin/phpstan analyse --level=5 src/
```

## Performance Monitoring in Production

### Application Metrics
```php
// monitoring/PerformanceMetrics.php
class PerformanceMetrics
{
    public static function record(string $operation, float $durationMs, array $tags = []): void
    {
        $metrics = [
            'operation' => $operation,
            'duration_ms' => $durationMs,
            'tags' => $tags,
            'timestamp' => now()->toISOString(),
            'memory_mb' => memory_get_usage(true) / 1024 / 1024,
        ];
        
        // Send to metrics collector (Prometheus, DataDog, etc.)
        if (class_exists('Prometheus\CollectorRegistry')) {
            self::sendToPrometheus($metrics);
        }
        
        // Log slow operations
        if ($durationMs > 1000) {
            Log::channel('performance')->warning('Slow operation', $metrics);
        }
    }
    
    private static function sendToPrometheus(array $metrics): void
    {
        // Implementation depends on your metrics setup
    }
}

// Middleware for automatic HTTP timing
class PerformanceMiddleware
{
    public function handle(Request $request, Closure $next): Response
    {
        $start = microtime(true);
        
        $response = $next($request);
        
        $duration = (microtime(true) - $start) * 1000;
        
        PerformanceMetrics::record('http_request', $duration, [
            'method' => $request->method(),
            'route' => $request->route()?->getName() ?? $request->path(),
            'status' => $response->getStatusCode(),
        ]);
        
        return $response;
    }
}
```

### Database Query Monitoring
```php
// monitoring/QueryMonitor.php
class QueryMonitor
{
    public static function boot(): void
    {
        DB::listen(function ($query) {
            if ($query->time > 500) { // > 500ms
                Log::channel('performance')->warning('Slow query detected', [
                    'sql' => $query->sql,
                    'bindings' => $query->bindings,
                    'time_ms' => $query->time,
                    'connection' => $query->connectionName,
                    'trace' => collect(debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 10))
                        ->take(5)
                        ->map(fn($t) => "{$t['file']}:{$t['line']} {$t['function']}")
                        ->toArray(),
                ]);
            }
            
            // Record all queries for metrics
            PerformanceMetrics::record('db_query', $query->time, [
                'connection' => $query->connectionName,
                'query_type' => self::getQueryType($query->sql),
            ]);
        });
    }
    
    private static function getQueryType(string $sql): string
    {
        $sql = trim(strtoupper($sql));
        if (str_starts_with($sql, 'SELECT')) return 'select';
        if (str_starts_with($sql, 'INSERT')) return 'insert';
        if (str_starts_with($sql, 'UPDATE')) return 'update';
        if (str_starts_with($sql, 'DELETE')) return 'delete';
        return 'other';
    }
}
```

## Performance Budgets

### Budget Configuration
```yaml
# performance-budget.yml
budgets:
  # API Response Times
  api:
    p50: 100ms
    p95: 300ms
    p99: 500ms
    error_rate: 0.1%
  
  # POS Operations (critical path)
  pos:
    load_screen: 2000ms
    add_to_cart: 100ms
    complete_sale: 500ms
    print_receipt: 3000ms
  
  # Database
  database:
    query_p95: 50ms
    query_p99: 200ms
    connection_pool_usage: 80%
  
  # Frontend
  frontend:
    fcp: 1800ms
    lcp: 2500ms
    fid: 100ms
    cls: 0.1
    tbt: 300ms
    js_budget: 200KB
    css_budget: 100KB
  
  # Infrastructure
  infrastructure:
    cpu_usage: 70%
    memory_usage: 80%
    disk_io_wait: 10%
    network_latency_p99: 50ms
```

### Budget Enforcement
```php
// monitoring/BudgetEnforcer.php
class BudgetEnforcer
{
    private array $budgets;
    
    public function __construct(array $budgets)
    {
        $this->budgets = $budgets;
    }
    
    public function check(string $metric, float $value): bool
    {
        $budget = $this->budgets[$metric] ?? null;
        if (!$budget) return true;
        
        $passed = $value <= $budget;
        
        if (!$passed) {
            Log::channel('performance')->error("Performance budget exceeded", [
                'metric' => $metric,
                'value' => $value,
                'budget' => $budget,
                'exceeded_by' => round((($value - $budget) / $budget) * 100, 1) . '%',
            ]);
            
            // Alert on-call
            $this->alert($metric, $value, $budget);
        }
        
        return $passed;
    }
    
    private function alert(string $metric, float $value, float $budget): void
    {
        // Send to PagerDuty, Slack, etc.
    }
}
```

## Running Tests

```bash
# k6 load test
k6 run tests/load/pos-load-test.js --env BASE_URL=https://staging.pos.com

# k6 with Docker
docker run --rm -i grafana/k6 run - < tests/load/pos-load-test.js

# Lighthouse CI
npx lighthouse-ci autorun

# PHPBench (microbenchmarks)
composer require --dev phpbench/phpbench
./vendor/bin/phpbench run benchmarks/

# Blackfire
blackfire run php artisan sale:benchmark
```