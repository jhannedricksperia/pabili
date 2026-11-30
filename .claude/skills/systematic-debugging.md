---
name: systematic-debugging
description: Systematic debugging patterns - scientific method, logging strategies, distributed tracing, profiling, and root cause analysis
---

# Systematic Debugging Skill

## Purpose
Structured debugging methodology using the scientific method - hypothesis-driven debugging, logging strategies, distributed tracing, profiling, and root cause analysis.

## Scientific Debugging Method

### 1. Observe & Define Problem
```php
// debugging/ProblemStatement.php
class ProblemStatement
{
    public function __construct(
        public string $what,           // What happened?
        public string $where,          // Where (component, environment)?
        public string $when,           // When (time, frequency)?
        public string $expected,       // Expected behavior
        public string $actual,         // Actual behavior
        public string $impact,         // Business impact
        public array $context,         // Environment, version, config
    ) {}
    
    public function toString(): string
    {
        return sprintf(
            "PROBLEM: %s\nEXPECTED: %s\nACTUAL: %s\nWHERE: %s\nWHEN: %s\nIMPACT: %s",
            $this->what, $this->expected, $this->actual, $this->where, $this->when, $this->impact
        );
    }
}

// Example
$problem = new ProblemStatement(
    what: "Sale total calculation incorrect",
    where: "SaleService::calculateTotal(), production",
    when: "Since v2.3.1 deploy, ~5% of transactions",
    expected: "Subtotal + Tax = Total",
    actual: "Total sometimes 1 cent off",
    impact: "Accounting reconciliation failures, customer complaints",
    context: [
        'php_version' => '8.2',
        'deploy_version' => 'v2.3.1',
        'database' => 'MySQL 8.0.33',
    ]
);
```

### 2. Form Hypothesis
```php
// debugging/Hypothesis.php
class Hypothesis
{
    public function __construct(
        public string $id,
        public string $description,     // "If X, then Y because Z"
        public string $prediction,      // Testable prediction
        public array $testSteps,        // How to verify
        public int $priority = 1,       // 1=high, 2=medium, 3=low
        public string $status = 'pending', // pending, testing, confirmed, rejected
    ) {}
}

// Hypothesis generation for the problem above
$hypotheses = [
    new Hypothesis(
        id: 'H1',
        description: 'Floating point precision in tax calculation',
        prediction: 'Using integer cents instead of floats will fix it',
        testSteps: [
            'Reproduce with known inputs',
            'Check if amounts stored as floats in DB',
            'Verify calculation uses float operations',
        ],
        priority: 1,
    ),
    new Hypothesis(
        id: 'H2',
        description: 'Race condition in concurrent updates',
        prediction: 'Adding row locking will prevent it',
        testSteps: [
            'Check if concurrent updates happen',
            'Review transaction isolation level',
            'Test with concurrent requests',
        ],
        priority: 2,
    ),
    new Hypothesis(
        id: 'H3',
        description: 'Rounding mode difference between PHP and MySQL',
        prediction: 'Explicit rounding mode will fix it',
        testSteps: [
            'Compare PHP round() vs MySQL ROUND()',
            'Check if calculation splits across app/DB',
        ],
        priority: 2,
    ),
];
```

### 3. Test & Iterate
```php
// debugging/DebugSession.php
class DebugSession
{
    private array $hypotheses = [];
    private array $evidence = [];
    private string $currentHypothesis = '';
    
    public function addHypothesis(Hypothesis $h): void
    {
        $this->hypotheses[$h->id] = $h;
    }
    
    public function testHypothesis(string $id, array $results): void
    {
        $h = $this->hypotheses[$id];
        $h->status = $results['confirmed'] ? 'confirmed' : 'rejected';
        $this->evidence[$id] = $results;
        
        if ($h->status === 'confirmed') {
            $this->currentHypothesis = $id;
        }
    }
    
    public function getNextHypothesis(): ?Hypothesis
    {
        return collect($this->hypotheses)
            ->where('status', 'pending')
            ->sortBy('priority')
            ->first();
    }
}
```

## Logging Strategies

### Structured Logging
```php
// debugging/StructuredLogger.php
class StructuredLogger
{
    public function debug(string $message, array $context = []): void
    {
        $this->log('debug', $message, $context);
    }
    
    public function info(string $message, array $context = []): void
    {
        $this->log('info', $message, $context);
    }
    
    public function warning(string $message, array $context = []): void
    {
        $this->log('warning', $message, $context);
    }
    
    public function error(string $message, array $context = []): void
    {
        $this->log('error', $message, $context);
    }
    
    private function log(string $level, string $message, array $context): void
    {
        $record = [
            'timestamp' => now()->toISOString(),
            'level' => $level,
            'message' => $message,
            'context' => array_merge($this->getDefaultContext(), $context),
            'trace_id' => request()->header('X-B3-TraceId'),
            'span_id' => request()->header('X-B3-SpanId'),
        ];
        
        // Write to appropriate handler
        Log::channel('structured')->$level($message, $record);
    }
    
    private function getDefaultContext(): array
    {
        return [
            'app' => config('app.name'),
            'environment' => config('app.env'),
            'version' => config('app.version'),
            'request_id' => request()->header('X-Request-ID'),
            'user_id' => auth()->id(),
            'ip' => request()->ip(),
            'url' => request()->fullUrl(),
            'method' => request()->method(),
        ];
    }
}

// Usage in code
class SaleService
{
    public function calculateTotal(Sale $sale): Money
    {
        $logger = app(StructuredLogger::class);
        
        $logger->debug('Calculating sale total', [
            'sale_id' => $sale->id,
            'item_count' => $sale->items->count(),
            'subtotal' => $sale->subtotal->getCents(),
        ]);
        
        try {
            $total = $this->doCalculation($sale);
            
            $logger->info('Sale total calculated', [
                'sale_id' => $sale->id,
                'total' => $total->getCents(),
            ]);
            
            return $total;
        } catch (\Throwable $e) {
            $logger->error('Sale total calculation failed', [
                'sale_id' => $sale->id,
                'error' => $e->getMessage(),
                'trace' => $e->getTraceAsString(),
            ]);
            throw $e;
        }
    }
}
```

### Debug Log Levels
```php
// config/logging.php
'channels' => [
    'debug' => [
        'driver' => 'daily',
        'path' => storage_path('logs/debug.log'),
        'level' => 'debug',
        'formatter' => \Monolog\Formatter\JsonFormatter::class,
        'formatter_with' => [
            'date_format' => 'c',
        ],
    ],
    
    'structured' => [
        'driver' => 'daily',
        'path' => storage_path('logs/structured.log'),
        'level' => 'info',
        'formatter' => \Monolog\Formatter\JsonFormatter::class,
    ],
    
    'audit' => [
        'driver' => 'daily',
        'path' => storage_path('logs/audit.log'),
        'level' => 'info',
        'formatter' => \Monolog\Formatter\JsonFormatter::class,
    ],
    
    'performance' => [
        'driver' => 'daily',
        'path' => storage_path('logs/performance.log'),
        'level' => 'info',
        'formatter' => \Monolog\Formatter\JsonFormatter::class,
    ],
],
```

### Conditional Debug Logging
```php
// debugging/DebugLogger.php
class DebugLogger
{
    private bool $enabled;
    private array $tags = [];
    
    public function __construct()
    {
        $this->enabled = config('debug.enabled', false) || 
                         request()->header('X-Debug-Mode') === 'true';
    }
    
    public function enable(string ...$tags): void
    {
        $this->enabled = true;
        $this->tags = $tags;
    }
    
    public function log(string $tag, string $message, array $data = []): void
    {
        if (!$this->enabled) return;
        if (!empty($this->tags) && !in_array($tag, $this->tags)) return;
        
        $record = [
            'tag' => $tag,
            'message' => $message,
            'data' => $data,
            'timestamp' => microtime(true),
            'memory' => memory_get_usage(true),
            'trace' => debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 5),
        ];
        
        Log::channel('debug')->info($tag . ': ' . $message, $record);
    }
    
    // Convenience methods
    public function sql(string $query, array $bindings = [], float $time = 0): void
    {
        $this->log('sql', $query, ['bindings' => $bindings, 'time_ms' => $time * 1000]);
    }
    
    public function http(string $method, string $url, int $status, float $time): void
    {
        $this->log('http', "$method $url", ['status' => $status, 'time_ms' => $time * 1000]);
    }
    
    public function cache(string $operation, string $key, bool $hit): void
    {
        $this->log('cache', "$operation $key", ['hit' => $hit]);
    }
}

// Usage
DebugLogger::log('sale_calculation', 'Starting calculation', ['sale_id' => 123]);
DebugLogger::sql('SELECT * FROM sales WHERE id = ?', [123], 0.005);
```

## Distributed Tracing

### OpenTelemetry Integration
```php
// debugging/TracingService.php
use OpenTelemetry\API\Trace\TracerInterface;
use OpenTelemetry\API\Trace\SpanKind;

class TracingService
{
    private TracerInterface $tracer;
    
    public function __construct(TracerInterface $tracer)
    {
        $this->tracer = $tracer;
    }
    
    public function trace(string $name, callable $callback, array $attributes = []): mixed
    {
        return $this->tracer->inSpan($name, function ($span) use ($callback, $attributes) {
            foreach ($attributes as $key => $value) {
                $span->setAttribute($key, $value);
            }
            return $callback($span);
        }, [
            'kind' => SpanKind::KIND_INTERNAL,
        ]);
    }
    
    public function traceHttp(string $name, callable $callback): mixed
    {
        return $this->trace($name, $callback, [
            'http.method' => request()->method(),
            'http.url' => request()->fullUrl(),
            'http.scheme' => request()->getScheme(),
        ]);
    }
    
    public function traceDb(string $name, string $query, callable $callback): mixed
    {
        return $this->trace($name, $callback, [
            'db.system' => 'mysql',
            'db.statement' => $query,
            'db.operation' => strtoupper(explode(' ', trim($query))[0]),
        ]);
    }
}

// Usage
class SaleService
{
    public function __construct(private TracingService $tracing) {}
    
    public function completeSale(Sale $sale): Sale
    {
        return $this->tracing->trace('SaleService.completeSale', function () use ($sale) {
            $this->validateSale($sale);
            $this->processPayment($sale);
            $this->updateInventory($sale);
            $this->emitEvents($sale);
            return $sale;
        }, ['sale.id' => $sale->id]);
    }
}
```

### Context Propagation
```php
// Middleware for trace context
class TracingMiddleware
{
    public function handle(Request $request, Closure $next): Response
    {
        // Extract trace context from headers
        $traceParent = $request->header('traceparent');
        $traceState = $request->header('tracestate');
        
        // Store in context for downstream use
        Context::set('traceparent', $traceParent);
        Context::set('tracestate', $traceState);
        
        // Add to response for client
        $response = $next($request);
        
        $response->headers->set('traceparent', Context::get('traceparent') ?? '');
        
        return $response;
    }
}
```

## Profiling

### Application Profiling (Blackfire/XHProf)
```php
// debugging/Profiler.php
class Profiler
{
    public static function profile(string $name, callable $callback): mixed
    {
        if (!extension_loaded('xhprof')) {
            return $callback();
        }
        
        xhprof_enable(XHPROF_FLAGS_CPU | XHPROF_FLAGS_MEMORY);
        
        try {
            $result = $callback();
        } finally {
            $data = xhprof_disable();
            self::saveProfile($name, $data);
        }
        
        return $result;
    }
    
    private static function saveProfile(string $name, array $data): void
    {
        $filename = storage_path("profiles/{$name}_" . date('Ymd_His') . ".xhprof");
        file_put_contents($filename, serialize($data));
    }
}

// Usage
$result = Profiler::profile('sale_calculation', function () {
    return $saleService->calculateTotal($sale);
});
```

### Database Query Profiling
```php
// debugging/QueryProfiler.php
class QueryProfiler
{
    public static function enable(): void
    {
        DB::listen(function ($query) {
            if ($query->time > 100) { // > 100ms
                Log::channel('performance')->warning('Slow query', [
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
        });
    }
    
    public static function profileQuery(string $sql, array $bindings = []): array
    {
        $start = microtime(true);
        $result = DB::select($sql, $bindings);
        $time = microtime(true) - $start;
        
        // Get EXPLAIN
        $explain = DB::select("EXPLAIN FORMAT=JSON $sql", $bindings);
        
        return [
            'result' => $result,
            'time_ms' => $time * 1000,
            'row_count' => count($result),
            'explain' => $explain[0] ?? null,
        ];
    }
}
```

### Memory Profiling
```php
// debugging/MemoryProfiler.php
class MemoryProfiler
{
    public static function track(string $label, callable $callback): mixed
    {
        $before = memory_get_usage(true);
        $peakBefore = memory_get_peak_usage(true);
        
        $result = $callback();
        
        $after = memory_get_usage(true);
        $peakAfter = memory_get_peak_usage(true);
        
        Log::channel('performance')->info("Memory: $label", [
            'memory_used_mb' => round(($after - $before) / 1024 / 1024, 2),
            'peak_memory_mb' => round(($peakAfter - $peakBefore) / 1024 / 1024, 2),
            'current_memory_mb' => round($after / 1024 / 1024, 2),
        ]);
        
        return $result;
    }
}
```

## Root Cause Analysis

### 5 Whys Template
```php
// debugging/FiveWhys.php
class FiveWhys
{
    public function analyze(string $problem): array
    {
        $whys = [];
        $current = $problem;
        
        for ($i = 1; $i <= 5; $i++) {
            $answer = $this->askWhy($current);
            $whys[] = "Why $i: $current => $answer";
            
            if ($this->isRootCause($answer)) {
                break;
            }
            
            $current = $answer;
        }
        
        return $whys;
    }
    
    private function isRootCause(string $answer): bool
    {
        // Root cause typically involves process, policy, or system design
        $rootCauseKeywords = ['process', 'policy', 'design', 'architecture', 'missing', 'not implemented'];
        return str_contains(strtolower($answer), $rootCauseKeywords);
    }
}

// Example output:
// Why 1: Sale total off by 1 cent => Floating point calculation
// Why 2: Floating point calculation => Using float for money
// Why 3: Using float for money => Developer didn't know about integer cents pattern
// Why 4: Developer didn't know => No code review caught it
// Why 5: No code review caught it => Missing coding standards for financial calculations
// ROOT CAUSE: Missing coding standards for financial calculations
```

### Fishbone Diagram (Ishikawa)
```php
// debugging/Fishbone.php
class FishboneAnalysis
{
    public function analyze(string $problem): array
    {
        return [
            'problem' => $problem,
            'categories' => [
                'People' => [
                    'Insufficient training on financial calculations',
                    'No code review checklist for money handling',
                ],
                'Process' => [
                    'No automated tests for rounding edge cases',
                    'Deploy process lacks financial validation',
                ],
                'Technology' => [
                    'PHP float precision limitations',
                    'Database stores amounts as DECIMAL but app uses float',
                ],
                'Environment' => [
                    'Production data volume higher than test',
                    'Concurrent transactions not tested',
                ],
                'Management' => [
                    'Technical debt not prioritized',
                    'No coding standards document',
                ],
            ],
        ];
    }
}
```

## Debugging Tools

### REPL Debugging
```bash
# Laravel Tinker for interactive debugging
php artisan tinker

# PsySH with debug
>>> $sale = Sale::find(123);
>>> $sale->calculateTotal();
>>> debug($sale->items->map->total);
```

### Debug Bar (Development)
```php
// composer require barryvdh/laravel-debugbar

// Add to routes/web.php (dev only)
if (app()->environment('local')) {
    Route::get('/_debugbar/assets/{path}', function ($path) {
        return response()->file(base_path("vendor/barryvdh/laravel-debugbar/src/assets/$path"));
    });
}
```

### Production Debugging (Safe)
```php
// debugging/ProductionDebugger.php
class ProductionDebugger
{
    public static function snapshot(string $key, mixed $value): void
    {
        // Only for authorized users
        if (!auth()->user()?->hasRole('developer')) return;
        
        Cache::put("debug:snapshot:$key", [
            'value' => $value,
            'timestamp' => now(),
            'user' => auth()->id(),
            'request' => request()->fullUrl(),
        ], now()->addMinutes(10));
    }
    
    public static function trace(string $message): void
    {
        if (!config('debug.production_trace')) return;
        
        Log::channel('structured')->debug($message, [
            'trace' => collect(debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 20))
                ->map(fn($t) => "{$t['file']}:{$t['line']} {$t['function']}()")
                ->toArray(),
        ]);
    }
}
```

## Incident Response

### Debug Checklist
```markdown
# Production Debug Checklist

## Immediate (0-5 min)
- [ ] Acknowledge alert
- [ ] Check dashboard for error rate/latency
- [ ] Check recent deployments
- [ ] Check dependency status (DB, Redis, external APIs)

## Investigation (5-30 min)
- [ ] Correlate logs with trace IDs
- [ ] Check error patterns (specific endpoint, user, data)
- [ ] Review recent code changes in affected area
- [ ] Check resource utilization (CPU, memory, disk, connections)
- [ ] Verify database performance (slow queries, locks)

## Hypothesis Testing (30-60 min)
- [ ] Form hypotheses (use template)
- [ ] Test highest priority first
- [ ] Document evidence
- [ ] Escalate if needed

## Resolution
- [ ] Apply fix or workaround
- [ ] Verify fix works
- [ ] Monitor for regression
- [ ] Document root cause
- [ ] Create follow-up ticket for permanent fix
```

### Post-Mortem Template
```markdown
# Incident Post-Mortem

## Summary
- **Date**: 
- **Duration**: 
- **Severity**: SEV-1/2/3
- **Impact**: 

## Timeline
| Time | Event |
|------|-------|
|      |       |

## Root Cause
**What happened:**
**Why it happened (5 Whys):**
**Contributing factors:**

## Resolution
**What fixed it:**
**Workaround applied:**

## Action Items
| Action | Owner | Due Date | Status |
|--------|-------|----------|--------|
|        |       |          |        |

## Lessons Learned
- 
- 
```