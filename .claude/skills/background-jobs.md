---
name: background-jobs
description: Background job processing patterns, queue management, retry strategies, scheduling, and monitoring
---

# Background Jobs Skill

## Purpose
Patterns for reliable, scalable background job processing — queue design, retry policies, scheduling, monitoring, and operational best practices.

## Queue Architecture

### Queue Types & Priorities
```php
// config/queue.php
return [
    'connections' => [
        'redis' => [
            'driver' => 'redis',
            'connection' => 'default',
            'queue' => 'default',
            'retry_after' => 90,
            'block_for' => 5,
        ],
    ],
    
    // Named queues by priority
    'queues' => [
        'critical' => ['retry_after' => 30, 'timeout' => 60],      // Payments, fraud checks
        'high' => ['retry_after' => 60, 'timeout' => 120],         // Order confirmation, inventory
        'default' => ['retry_after' => 90, 'timeout' => 180],      // Standard jobs
        'low' => ['retry_after' => 300, 'timeout' => 600],         // Reports, exports, cleanup
        'emails' => ['retry_after' => 120, 'timeout' => 60],       // Notifications
        'webhooks' => ['retry_after' => 60, 'timeout' => 30],      // External callbacks
        'maintenance' => ['retry_after' => 600, 'timeout' => 1800], // DB cleanup, aggregation
    ],
];
```

### Job Structure
```php
// app/Jobs/ProcessOrderJob.php
class ProcessOrderJob implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;
    
    // Queue configuration
    public $queue = 'high';
    public $timeout = 120;
    public $tries = 3;
    public $backoff = [10, 30, 60]; // seconds
    public $maxExceptions = 3;
    
    // Unique job prevention
    public $uniqueFor = 3600; // seconds
    
    public function __construct(
        public readonly string $orderId,
        public readonly array $options = [],
    ) {}
    
    public function handle(OrderService $orderService): void
    {
        $order = Order::findOrFail($this->orderId);
        
        // Idempotency check
        if ($order->status !== OrderStatus::PENDING) {
            Log::info("Order {$this->orderId} already processed, skipping");
            return;
        }
        
        $orderService->process($order, $this->options);
    }
    
    // Tags for monitoring
    public function tags(): array
    {
        return ['order', 'order:' . $this->orderId];
    }
    
    // Middleware
    public function middleware(): array
    {
        return [
            new RateLimited('payment-api', 10, 60), // Max 10/min to payment API
            new SkipIfOrderNotPending($this->orderId),
        ];
    }
}
```

## Retry Strategies

### Exponential Backoff
```php
// config/queue.php
'connections' => [
    'redis' => [
        // ...
        'retry_after' => 90,
    ],
],

// Job-level backoff
class ExponentialBackoffJob implements ShouldQueue
{
    public $tries = 5;
    
    public function backoff(): array
    {
        return [10, 30, 60, 300, 900]; // 10s, 30s, 1m, 5m, 15m
    }
    
    // Or dynamic
    public function backoff(): \Generator
    {
        $delay = 10;
        for ($i = 0; $i < $this->tries; $i++) {
            yield $delay;
            $delay = min($delay * 2, 3600); // Cap at 1 hour
        }
    }
}
```

### Retry Conditions
```php
class SmartRetryJob implements ShouldQueue
{
    public $tries = 5;
    
    public function retryUntil(): DateTime
    {
        return now()->addHours(24);
    }
    
    // Custom retry logic
    public function failed(Throwable $exception): void
    {
        // Don't retry on validation errors
        if ($exception instanceof ValidationException) {
            $this->release(0); // Fail immediately
            return;
        }
        
        // Retry on transient failures
        if ($exception instanceof TransientException) {
            $this->release(30);
            return;
        }
        
        // Default retry
        $this->release(60);
    }
}
```

### Dead Letter Queue
```php
// Failed job handling
class HandleFailedJobs
{
    public function handle(JobFailed $event): void
    {
        $job = $event->job;
        $exception = $event->exception;
        
        // Log with context
        Log::channel('failed_jobs')->error('Job failed', [
            'job' => get_class($job),
            'payload' => $job->payload(),
            'exception' => $exception->getMessage(),
            'trace' => $exception->getTraceAsString(),
            'attempts' => $job->attempts(),
        ]);
        
        // Alert on critical jobs
        if ($this->isCriticalJob($job)) {
            $this->alertOnCall($job, $exception);
        }
        
        // Move to DLQ after max retries
        if ($job->attempts() >= $job->maxTries()) {
            $this->moveToDLQ($job, $exception);
        }
    }
    
    private function moveToDLQ($job, \Throwable $exception): void
    {
        DLQEntry::create([
            'job_class' => get_class($job),
            'payload' => $job->payload(),
            'exception' => $exception->getMessage(),
            'trace' => $exception->getTraceAsString(),
            'failed_at' => now(),
            'queue' => $job->getQueue(),
        ]);
        
        // Remove from failed jobs table
        $job->delete();
    }
}

// DLQ retry command
class RetryDLQCommand extends Command
{
    protected $signature = 'queue:retry-dlq {--job-class=} {--since=}';
    
    public function handle(): int
    {
        $query = DLQEntry::query();
        
        if ($this->option('job-class')) {
            $query->where('job_class', $this->option('job-class'));
        }
        if ($this->option('since')) {
            $query->where('failed_at', '>=', $this->option('since'));
        }
        
        $entries = $query->get();
        
        foreach ($entries as $entry) {
            $job = unserialize($entry->payload);
            $job->release(0); // Re-queue immediately
            $entry->delete();
            $this->info("Retried: {$entry->job_class}");
        }
        
        return 0;
    }
}
```

## Job Chaining & Batching

### Chaining (Sequential)
```php
// Process order → Reserve inventory → Charge payment → Confirm
ProcessOrderJob::dispatch($orderId)
    ->chain([
        new ReserveInventoryJob($orderId),
        new ChargePaymentJob($orderId),
        new ConfirmOrderJob($orderId),
        new SendConfirmationEmailJob($orderId),
    ])
    ->catch([
        new HandleOrderFailureJob($orderId),
    ]);
```

### Batching (Parallel)
```php
// Send emails to all customers in batch
$batch = Bus::batch([
    new SendEmailJob($user1->id, $template),
    new SendEmailJob($user2->id, $template),
    new SendEmailJob($user3->id, $template),
])->then(function (Batch $batch) {
    Log::info("Batch {$batch->id} completed");
})->catch(function (Batch $batch, Throwable $e) {
    Log::error("Batch {$batch->id} failed: {$e->getMessage()}");
})->finally(function (Batch $batch) {
    // Cleanup
})->dispatch();

// With progress tracking
$batch = Bus::batch($jobs)->dispatch();
$batch->addCallback(function (Batch $batch) {
    Cache::put("batch:{$batch->id}:progress", [
        'total' => $batch->totalJobs,
        'processed' => $batch->processedJobs(),
        'failed' => $batch->failedJobs,
    ], 3600);
});
```

### Batch with Chunking (Large Datasets)
```php
class ExportOrdersJob implements ShouldQueue
{
    public function handle(): void
    {
        $filters = $this->filters;
        $chunkSize = 1000;
        
        Order::query()
            ->where($filters)
            ->orderBy('id')
            ->chunkById($chunkSize, function ($orders) {
                $jobs = $orders->map(fn ($o) => new ExportOrderRowJob($o->id))->toArray();
                
                Bus::batch($jobs)
                    ->name("export-{$this->exportId}")
                    ->dispatch();
            });
    }
}
```

## Scheduling

### Laravel Scheduler
```php
// app/Console/Kernel.php
protected function schedule(Schedule $schedule): void
{
    // Every minute
    $schedule->command('orders:check-expired')->everyMinute()
        ->withoutOverlapping(10) // Max 10 min lock
        ->runInBackground();
    
    // Hourly
    $schedule->job(new AggregateSalesJob)->hourly()
        ->at(':05')
        ->timezone('Asia/Manila');
    
    // Daily at midnight
    $schedule->job(new GenerateDailyReportJob)->dailyAt('00:00')
        ->timezone('Asia/Manila')
        ->withoutOverlapping();
    
    // Weekly
    $schedule->job(new WeeklyInventoryAuditJob)->weekly()
        ->mondays()
        ->at('02:00');
    
    // Custom cron
    $schedule->job(new CleanupOldSessionsJob)->cron('0 */6 * * *')
        ->description('Clean expired sessions every 6 hours');
    
    // Conditional
    $schedule->job(new BackupDatabaseJob)->dailyAt('03:00')
        ->when(fn () => config('app.backup_enabled'))
        ->onOneServer(); // Only one server in cluster
    
    // With output logging
    $schedule->command('telescope:prune --hours=72')->daily()
        ->outputStoragePath(storage_path('logs/scheduler'));
}
```

### Dynamic Scheduling
```php
class DynamicScheduler
{
    public function scheduleReminder(string $orderId, Carbon $remindAt): void
    {
        $job = new SendOrderReminderJob($orderId);
        
        // Schedule for specific time
        $job->delay($remindAt->diffInSeconds(now()));
        
        // Or use scheduler for recurring
        $this->scheduler->job($job)
            ->cron($remindAt->format('i H d m *')) // One-time cron
            ->description("Reminder for order {$orderId}");
    }
    
    public function scheduleRecurring(string $jobClass, array $data, string $cron): void
    {
        $this->scheduler->job(new $jobClass(...$data))
            ->cron($cron)
            ->withoutOverlapping()
            ->runInBackground();
    }
}
```

## Rate Limiting in Jobs

### Throttle External API Calls
```php
class RateLimited implements ShouldQueue
{
    public function __construct(
        private string $limiter,
        private int $maxAttempts,
        private int $decayMinutes,
    ) {}
    
    public function handle($job, $next): void
    {
        $limiter = app(RateLimiter::class);
        $key = "ratelimit:{$this->limiter}";
        
        if ($limiter->tooManyAttempts($key, $this->maxAttempts)) {
            $seconds = $limiter->availableIn($key);
            $job->release($seconds);
            return;
        }
        
        $limiter->hit($key, $this->decayMinutes * 60);
        $next($job);
    }
}

// Usage
public function middleware(): array
{
    return [
        new RateLimited('stripe-api', 100, 1),    // 100 req/min
        new RateLimited('shipping-api', 30, 1),   // 30 req/min
        new RateLimited('email-api', 500, 1),     // 500 req/min
    ];
}
```

### Concurrency Control
```php
class ConcurrencyLimited implements ShouldQueue
{
    public function __construct(
        private string $lockKey,
        private int $maxConcurrent = 1,
    ) {}
    
    public function handle($job, $next): void
    {
        $lock = Cache::lock($this->lockKey, 300, $this->maxConcurrent);
        
        if (!$lock->get()) {
            $job->release(10); // Wait 10s
            return;
        }
        
        try {
            $next($job);
        } finally {
            $lock->release();
        }
    }
}

// Usage: Only 3 concurrent inventory syncs
public function middleware(): array
{
    return [
        new ConcurrencyLimited('inventory-sync', 3),
    ];
}
```

## Monitoring & Observability

### Horizon Dashboard
```bash
# Install
composer require laravel/horizon

# Publish
php artisan horizon:install

# Config (config/horizon.php)
'environments' => [
    'production' => [
        'supervisor-default' => [
            'connection' => 'redis',
            'queue' => ['critical', 'high', 'default', 'low'],
            'balance' => 'auto',
            'processes' => 10,
            'tries' => 3,
            'timeout' => 120,
            'memory' => 128,
        ],
        'supervisor-emails' => [
            'connection' => 'redis',
            'queue' => ['emails'],
            'processes' => 5,
            'timeout' => 60,
        ],
        'supervisor-webhooks' => [
            'connection' => 'redis',
            'queue' => ['webhooks'],
            'processes' => 3,
            'tries' => 5,
            'timeout' => 30,
        ],
    ],
],

# Metrics
'metrics' => [
    'trim_snapshots' => [
        'job' => 24 * 60,     // 24 hours
        'queue' => 24 * 60,
        'throughput' => 24 * 60,
    ],
],
```

### Custom Metrics
```php
class JobMetrics
{
    public function __construct(
        private Counter $jobsDispatched,
        private Counter $jobsCompleted,
        private Counter $jobsFailed,
        private Histogram $jobDuration,
        private Gauge $queueSize,
    ) {}
    
    public function recordDispatched(string $job, string $queue): void
    {
        $this->jobsDispatched->inc(['job' => $job, 'queue' => $queue]);
    }
    
    public function recordCompleted(string $job, float $duration, bool $success): void
    {
        $this->jobsCompleted->inc(['job' => $job, 'success' => $success ? 'true' : 'false']);
        $this->jobDuration->observe($duration, ['job' => $job]);
    }
    
    public function updateQueueSizes(): void
    {
        foreach (['critical', 'high', 'default', 'low', 'emails'] as $queue) {
            $size = Redis::llen("queues:{$queue}");
            $this->queueSize->set($size, ['queue' => $queue]);
        }
    }
}

// Job middleware for metrics
class MetricsMiddleware
{
    public function handle($job, $next): void
    {
        $start = microtime(true);
        $jobClass = get_class($job);
        $queue = $job->getQueue();
        
        try {
            $next($job);
            $metrics->recordCompleted($jobClass, microtime(true) - $start, true);
        } catch (\Throwable $e) {
            $metrics->recordCompleted($jobClass, microtime(true) - $start, false);
            throw $e;
        }
    }
}
```

### Health Checks
```php
class QueueHealthCheck
{
    public function check(): array
    {
        $queues = ['critical', 'high', 'default', 'low', 'emails', 'webhooks'];
        $results = [];
        $overall = 'healthy';
        
        foreach ($queues as $queue) {
            $size = Redis::llen("queues:{$queue}");
            $failed = Redis::llen("queues:{$queue}:failed");
            $delayed = Redis::zcard("queues:{$queue}:delayed");
            
            $status = 'healthy';
            if ($size > 10000) $status = 'warning';
            if ($size > 50000) $status = 'critical';
            if ($failed > 100) $status = 'warning';
            
            $results[$queue] = [
                'size' => $size,
                'failed' => $failed,
                'delayed' => $delayed,
                'status' => $status,
            ];
            
            if ($status === 'critical') $overall = 'critical';
            elseif ($status === 'warning' && $overall === 'healthy') $overall = 'warning';
        }
        
        // Check workers
        $workers = $this->getActiveWorkers();
        $results['workers'] = $workers;
        
        return [
            'status' => $overall,
            'queues' => $results,
            'timestamp' => now()->toISOString(),
        ];
    }
    
    private function getActiveWorkers(): array
    {
        // Parse Horizon Redis keys or use Horizon API
        return Horizon::workers()->map(fn ($w) => [
            'id' => $w['id'],
            'queue' => $w['queue'],
            'memory' => $w['memory'],
            'status' => $w['status'],
        ])->toArray();
    }
}
```

## Testing

### Job Testing
```php
// tests/Jobs/ProcessOrderJobTest.php
it('processes order and updates status', function () {
    $order = Order::factory()->create(['status' => OrderStatus::PENDING]);
    
    ProcessOrderJob::dispatchSync($order->id);
    
    $this->assertDatabaseHas('orders', [
        'id' => $order->id,
        'status' => OrderStatus::CONFIRMED->value,
    ]);
});

it('retries on transient failure', function () {
    $order = Order::factory()->create();
    
    // Mock service to fail first time
    $this->mock(OrderService::class, function ($mock) {
        $mock->shouldReceive('process')
            ->once()
            ->andThrow(new TransientException('Gateway timeout'))
            ->shouldReceive('process')
            ->once()
            ->andReturn(true);
    });
    
    $job = new ProcessOrderJob($order->id);
    $job->tries = 2;
    $job->backoff = [0]; // Immediate retry for test
    
    $job->handle(app(OrderService::class));
    
    // Should succeed on retry
});

it('does not retry on validation error', function () {
    $order = Order::factory()->create();
    
    $this->mock(OrderService::class, function ($mock) {
        $mock->shouldReceive('process')
            ->once()
            ->andThrow(new ValidationException('Invalid data'));
    });
    
    $job = new ProcessOrderJob($order->id);
    $job->tries = 3;
    
    expect(fn () => $job->handle(app(OrderService::class)))
        ->toThrow(ValidationException::class);
});

it('chains jobs correctly', function () {
    Queue::fake();
    
    ProcessOrderJob::dispatch($orderId)
        ->chain([
            new ReserveInventoryJob($orderId),
            new ChargePaymentJob($orderId),
        ]);
    
    Queue::assertPushed(ProcessOrderJob::class);
    Queue::assertPushedInChain(ReserveInventoryJob::class, ProcessOrderJob::class);
    Queue::assertPushedInChain(ChargePaymentJob::class, ReserveInventoryJob::class);
});
```

## Operational Best Practices

### Job Design Principles
1. **Idempotent** - Safe to run multiple times
2. **Small payload** - Pass IDs, not full objects
3. **Self-contained** - Fetch fresh data in `handle()`
4. **Observable** - Log start/end, emit metrics
5. **Fail fast** - Validate early, throw specific exceptions

### Deployment
```bash
# Supervisor config for workers
[program:horizon]
command=php /var/www/html/artisan horizon
autostart=true
autorestart=true
user=www-data
numprocs=1
redirect_stderr=true
stdout_logfile=/var/log/horizon.log

# Graceful shutdown on deploy
# In deploy script:
php artisan horizon:terminate
# Wait for workers to finish current jobs
sleep 30
# Then deploy
```

### Queue Monitoring Commands
```bash
# Monitor in real-time
php artisan horizon:monitor

# Pause/resume queues
php artisan horizon:pause
php artisan horizon:pause --queue=emails
php artisan horizon:resume

# Clear failed jobs
php artisan horizon:failed clear
php artisan horizon:failed retry all

# View metrics
php artisan horizon:metrics
```