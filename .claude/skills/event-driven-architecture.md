---
name: event-driven-architecture
description: Event-driven architecture patterns, event sourcing, CQRS, message brokers, and distributed system design
---

# Event-Driven Architecture Skill

## Purpose
Patterns for building scalable, resilient systems using events — event sourcing, CQRS, saga pattern, and message-driven communication.

## Core Concepts

### Event
```php
// Immutable fact that happened in the past
final readonly class OrderCreated
{
    public function __construct(
        public string $eventId,           // UUID
        public string $aggregateId,       // Order ID
        public int $version,              // Aggregate version
        public DateTimeImmutable $occurredAt,
        public array $payload,            // Domain data
        public array $metadata = [],      // Correlation ID, causation ID, user ID
    ) {}
}
```

### Event vs Command vs Query
| Type | Intent | Response | Example |
|------|--------|----------|---------|
| **Command** | Change state | Success/Failure | `CreateOrder`, `CancelOrder` |
| **Event** | Notify something happened | None (fire-and-forget) | `OrderCreated`, `PaymentReceived` |
| **Query** | Read data | Data | `GetOrder`, `ListOrders` |

## Architecture Patterns

### 1. Event Notification (Simple)
```
┌─────────────┐     OrderCreated      ┌─────────────┐
│   Order     │ ─────────────────────▶ │  Inventory  │
│  Service    │                        │  Service    │
└─────────────┘                        └─────────────┘
       │                                      │
       ▼                                      ▼
┌─────────────┐                        ┌─────────────┐
│  Payment    │ ◀───────────────────── │  Shipping   │
│  Service    │   PaymentReserved      │  Service    │
└─────────────┘                        └─────────────┘
```
- Services emit events after local transaction
- No guaranteed consistency (eventual)
- Simple but can lead to inconsistency

### 2. Event-Carried State Transfer
```php
// Each service maintains its own copy of relevant data
class CustomerProjection
{
    public function handle(CustomerRegistered $event): void
    {
        // Local read model
        $this->db->insert('customers', [
            'id' => $event->customerId,
            'name' => $event->name,
            'email' => $event->email,
            'tier' => $event->tier,
        ]);
    }
    
    public function handle(CustomerTierChanged $event): void
    {
        $this->db->update('customers', ['tier' => $event->newTier], ['id' => $event->customerId]);
    }
}
```
- Services subscribe to events and build local read models
- No synchronous calls between services
- Data duplicated but read-optimized

### 3. Event Sourcing
```php
// Aggregate stores events, not state
class Order
{
    /** @var array<int, Event> */
    private array $uncommittedEvents = [];
    private int $version = 0;
    
    public function __construct(
        private string $id,
        private OrderStatus $status = OrderStatus::PENDING,
    ) {}
    
    public static function reconstitute(string $id, array $events): self
    {
        $order = new self($id);
        foreach ($events as $event) {
            $order->apply($event, false); // Don't track as new
        }
        return $order;
    }
    
    public function confirm(): void
    {
        if ($this->status !== OrderStatus::PENDING) {
            throw new InvalidStateException();
        }
        
        $this->record(new OrderConfirmed($this->id, $this->version + 1));
    }
    
    private function record(Event $event): void
    {
        $this->apply($event, true);
        $this->uncommittedEvents[] = $event;
    }
    
    private function apply(Event $event, bool $isNew): void
    {
        match ($event::class) {
            OrderConfirmed::class => $this->status = OrderStatus::CONFIRMED,
            OrderCancelled::class => $this->status = OrderStatus::CANCELLED,
            // ...
        };
        
        if (!$isNew) $this->version = $event->version;
    }
    
    public function getUncommittedEvents(): array
    {
        return $this->uncommittedEvents;
    }
    
    public function markEventsCommitted(): void
    {
        $this->uncommittedEvents = [];
    }
}
```

### 4. CQRS (Command Query Responsibility Segregation)
```php
// Write Model (Commands)
class CreateOrderCommand
{
    public function __construct(
        public string $customerId,
        public array $items,
        public ?string $discountCode,
    ) {}
}

class CreateOrderHandler
{
    public function __construct(
        private OrderRepository $repository,
        private EventBus $eventBus,
    ) {}
    
    public function handle(CreateOrderCommand $command): string
    {
        $order = Order::create($command->customerId, $command->items);
        
        $this->repository->save($order);
        $this->eventBus->publish($order->getUncommittedEvents());
        $order->markEventsCommitted();
        
        return $order->getId();
    }
}

// Read Model (Queries)
class OrderReadModel
{
    public function __construct(private PDO $db) {}
    
    public function getOrder(string $id): ?array
    {
        return $this->db->query("
            SELECT o.*, c.name as customer_name, c.email as customer_email
            FROM orders_view o
            JOIN customers_view c ON o.customer_id = c.id
            WHERE o.id = ?
        ", [$id])->fetch();
    }
    
    public function listOrders(array $filters, int $page, int $perPage): Paginator
    {
        // Optimized query with denormalized view
        return $this->db->query("
            SELECT * FROM orders_view
            WHERE status = ? AND created_at >= ?
            ORDER BY created_at DESC
            LIMIT ? OFFSET ?
        ", [$filters['status'], $filters['dateFrom'], $perPage, ($page-1)*$perPage]);
    }
}
```

## Message Broker Patterns

### Publisher/Subscriber (Topic/Exchange)
```php
// Event Bus Interface
interface EventBus
{
    public function publish(Event ...$events): void;
    public function subscribe(string $eventType, callable $handler): void;
}

// Redis Streams Implementation
class RedisEventBus implements EventBus
{
    public function __construct(
        private Redis $redis,
        private string $streamPrefix = 'events',
    ) {}
    
    public function publish(Event ...$events): void
    {
        $entries = array_map(fn ($e) => [
            'event_type' => $e::class,
            'payload' => json_encode($e->payload),
            'metadata' => json_encode($e->metadata),
            'occurred_at' => $e->occurredAt->format('c'),
        ], $events);
        
        // Use pipeline for batch
        $this->redis->pipeline(function ($pipe) use ($entries) {
            foreach ($entries as $entry) {
                $pipe->xadd("{$this->streamPrefix}:{$entry['event_type']}", '*', $entry);
            }
        });
    }
    
    public function subscribe(string $eventType, callable $handler): void
    {
        // Consumer group per service
        $group = config('app.name') . '_' . $eventType;
        $stream = "{$this->streamPrefix}:{$eventType}";
        
        try {
            $this->redis->xgroup('CREATE', $stream, $group, '$', true);
        } catch (RedisException) {
            // Group exists
        }
        
        // Background worker processes messages
        $this->consume($stream, $group, $handler);
    }
    
    private function consume(string $stream, string $group, callable $handler): void
    {
        while (true) {
            $messages = $this->redis->xreadgroup(
                'GROUP', $group, 'consumer-1',
                'COUNT', 10,
                'BLOCK', 5000,
                'STREAMS', $stream, '>'
            );
            
            foreach ($messages[$stream] ?? [] as $id => $data) {
                try {
                    $event = $this->deserialize($data);
                    $handler($event);
                    $this->redis->xack($stream, $group, $id);
                } catch (\Throwable $e) {
                    // Dead letter queue after retries
                    $this->handleFailure($stream, $group, $id, $data, $e);
                }
            }
        }
    }
}
```

### RabbitMQ / AMQP Implementation
```php
class RabbitEventBus implements EventBus
{
    public function __construct(
        private AMQPConnection $connection,
        private string $exchange = 'domain_events',
    ) {}
    
    public function publish(Event ...$events): void
    {
        $channel = $this->connection->channel();
        $channel->exchange_declare($this->exchange, 'topic', false, true, false);
        
        foreach ($events as $event) {
            $routingKey = strtolower(str_replace('\\', '.', $event::class));
            
            $msg = new AMQPMessage(
                json_encode([
                    'event_id' => $event->eventId,
                    'event_type' => $event::class,
                    'payload' => $event->payload,
                    'metadata' => $event->metadata,
                    'occurred_at' => $event->occurredAt->format('c'),
                ]),
                [
                    'content_type' => 'application/json',
                    'delivery_mode' => 2, // Persistent
                    'message_id' => $event->eventId,
                    'timestamp' => $event->occurredAt->getTimestamp(),
                    'headers' => [
                        'correlation_id' => $event->metadata['correlation_id'] ?? null,
                        'causation_id' => $event->metadata['causation_id'] ?? null,
                    ],
                ]
            );
            
            $channel->basic_publish($msg, $this->exchange, $routingKey);
        }
    }
}
```

## Saga Pattern (Distributed Transactions)

### Choreography-Based
```php
// Each service listens and emits events
// Order Service
class OrderSaga
{
    public function handle(CreateOrderCommand $cmd): void
    {
        $order = Order::create($cmd->customerId, $cmd->items);
        $this->repository->save($order);
        $this->eventBus->publish(new OrderCreated($order->getId(), $order->getItems()));
    }
    
    public function handle(PaymentReserved $event): void
    {
        $order = $this->repository->find($event->orderId);
        $order->confirmPayment($event->paymentId);
        $this->repository->save($order);
        $this->eventBus->publish(new OrderConfirmed($order->getId()));
    }
    
    public function handle(PaymentFailed $event): void
    {
        $order = $this->repository->find($event->orderId);
        $order->cancel('Payment failed: ' . $event->reason);
        $this->repository->save($order);
        $this->eventBus->publish(new OrderCancelled($order->getId(), $event->reason));
    }
}

// Payment Service
class PaymentSaga
{
    public function handle(OrderCreated $event): void
    {
        try {
            $payment = $this->paymentGateway->reserve($event->customerId, $event->amount);
            $this->eventBus->publish(new PaymentReserved($event->orderId, $payment->id));
        } catch (PaymentException $e) {
            $this->eventBus->publish(new PaymentFailed($event->orderId, $e->getMessage()));
        }
    }
}
```

### Orchestration-Based (Central Coordinator)
```php
// Saga Orchestrator
class OrderSagaOrchestrator
{
    private array $steps = [
        'reserve_inventory' => ReserveInventoryStep::class,
        'reserve_payment' => ReservePaymentStep::class,
        'confirm_order' => ConfirmOrderStep::class,
        'schedule_shipping' => ScheduleShippingStep::class,
    ];
    
    public function execute(string $orderId, array $data): void
    {
        $saga = new SagaInstance($orderId, $data);
        $this->sagaRepository->save($saga);
        
        $this->executeStep($saga, 'reserve_inventory');
    }
    
    private function executeStep(SagaInstance $saga, string $stepName): void
    {
        $stepClass = $this->steps[$stepName];
        $step = new $stepClass($this->eventBus, $this->sagaRepository);
        
        try {
            $result = $step->execute($saga);
            $saga->recordStepSuccess($stepName, $result);
            
            $nextStep = $this->getNextStep($stepName);
            if ($nextStep) {
                $this->executeStep($saga, $nextStep);
            } else {
                $saga->complete();
            }
        } catch (\Throwable $e) {
            $this->compensate($saga, $stepName, $e);
        }
    }
    
    private function compensate(SagaInstance $saga, string $failedStep, \Throwable $e): void
    {
        $completedSteps = array_keys($saga->getCompletedSteps());
        $completedSteps = array_reverse($completedSteps);
        
        foreach ($completedSteps as $stepName) {
            $stepClass = $this->steps[$stepName];
            $step = new $stepClass($this->eventBus, $this->sagaRepository);
            $step->compensate($saga);
        }
        
        $saga->fail($e->getMessage());
        $this->sagaRepository->save($saga);
    }
}
```

## Outbox Pattern (Reliable Publishing)

### Problem
```
DB Transaction          Message Broker
    │                        │
    ├─ Save Order           │
    ├─ Save OrderItem       │
    │                        ├─ Publish OrderCreated  ❌ FAILS
    ├─ Commit               │
    │                        │
    ▼                        ▼
```
If publish fails after commit, event is lost.

### Solution: Transactional Outbox
```php
// 1. Save event to outbox table IN SAME TRANSACTION
class OrderService
{
    public function create(CreateOrderDTO $dto): Order
    {
        return DB::transaction(function () use ($dto) {
            $order = Order::create($dto);
            
            // Save to outbox
            OutboxEvent::create([
                'event_type' => OrderCreated::class,
                'aggregate_id' => $order->getId(),
                'payload' => json_encode([
                    'order_id' => $order->getId(),
                    'customer_id' => $order->getCustomerId(),
                    'items' => $order->getItems()->map(fn ($i) => [
                        'product_id' => $i->getProductId(),
                        'quantity' => $i->getQuantity(),
                    ])->toArray(),
                    'total' => $order->getTotalAmount()->getAmount(),
                ]),
                'metadata' => json_encode([
                    'correlation_id' => request()->header('X-Correlation-ID'),
                    'user_id' => auth()->id(),
                ]),
            ]);
            
            return $order;
        });
    }
}

// 2. Separate process publishes from outbox
class OutboxPublisher
{
    public function publishBatch(int $batchSize = 100): int
    {
        $events = OutboxEvent::where('published_at', null)
            ->orderBy('created_at')
            ->limit($batchSize)
            ->get();
        
        foreach ($events as $event) {
            try {
                $this->eventBus->publish($this->deserialize($event));
                $event->update(['published_at' => now()]);
            } catch (\Throwable $e) {
                $event->increment('retry_count');
                if ($event->retry_count >= 5) {
                    $event->update(['failed_at' => now(), 'error' => $e->getMessage()]);
                    $this->alertOnCall($event, $e);
                }
            }
        }
        
        return $events->count();
    }
}

// 3. Scheduler runs publisher every few seconds
// Laravel Scheduler
$schedule->call([OutboxPublisher::class, 'publishBatch'])
    ->everyMinute()
    ->runInBackground()
    ->withoutOverlapping();
```

### Outbox Table
```sql
CREATE TABLE outbox_events (
    id BIGSERIAL PRIMARY KEY,
    event_type VARCHAR(255) NOT NULL,
    aggregate_id VARCHAR(255) NOT NULL,
    payload JSONB NOT NULL,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    published_at TIMESTAMPTZ NULL,
    failed_at TIMESTAMPTZ NULL,
    retry_count INT DEFAULT 0,
    error TEXT NULL,
    
    INDEX idx_unpublished (published_at, created_at) WHERE published_at IS NULL
);
```

## Event Schema & Evolution

### Schema Registry (Avro/Protobuf)
```protobuf
// events/order_created.proto
syntax = "proto3";

package com.pabili.events;

message OrderCreated {
  string event_id = 1;
  string order_id = 2;
  string customer_id = 3;
  repeated OrderItem items = 4;
  int64 total_amount_cents = 5;
  string currency = 6;
  google.protobuf.Timestamp occurred_at = 7;
  Metadata metadata = 8;
}

message OrderItem {
  string product_id = 1;
  int32 quantity = 2;
  int64 unit_price_cents = 3;
}

message Metadata {
  string correlation_id = 1;
  string causation_id = 2;
  string user_id = 3;
  string trace_id = 4;
}
```

### Schema Evolution Rules
| Change | Compatibility | Action |
|--------|---------------|--------|
| Add optional field | ✅ Forward/Backward | Safe |
| Remove optional field | ✅ Forward/Backward | Safe |
| Add required field | ❌ Breaking | Add as optional first |
| Change field type | ❌ Breaking | Add new field, deprecate old |
| Rename field | ❌ Breaking | Add new, keep old, migrate |

## Idempotency

### Consumer-Side Deduplication
```php
class IdempotentEventHandler
{
    public function __construct(
        private Redis $redis,
        private int $ttl = 86400 * 7, // 7 days
    ) {}
    
    public function handle(Event $event, callable $handler): void
    {
        $key = "idempotency:{$event->eventId}";
        
        // Try to acquire lock
        $acquired = $this->redis->set($key, 'processing', 'NX', 'EX', $this->ttl);
        
        if (!$acquired) {
            // Check if already completed
            $status = $this->redis->get($key);
            if ($status === 'completed') {
                Log::debug("Event {$event->eventId} already processed");
                return;
            }
            // Still processing - could wait or reject
            throw new \RuntimeException("Event {$event->eventId} being processed");
        }
        
        try {
            $handler($event);
            $this->redis->set($key, 'completed', 'EX', $this->ttl);
        } catch (\Throwable $e) {
            $this->redis->del($key); // Allow retry
            throw $e;
        }
    }
}
```

## Testing

### Event Testing
```php
// tests/Unit/OrderSagaTest.php
it('publishes OrderCreated when order is created', function () {
    $eventBus = Mockery::mock(EventBus::class);
    $eventBus->shouldReceive('publish')
        ->once()
        ->with(Mockery::on(function ($event) {
            return $event instanceof OrderCreated
                && $event->orderId === 'ord_123'
                && count($event->items) === 2;
        }));
    
    $service = new OrderService($eventBus, ...);
    $service->create(new CreateOrderDTO(...));
});

it('compensates on payment failure', function () {
    $saga = new OrderSagaOrchestrator(...);
    
    // Mock steps
    $inventoryStep = Mockery::mock(ReserveInventoryStep::class);
    $inventoryStep->shouldReceive('execute')->andReturn(['reservation_id' => 'inv_123']);
    $inventoryStep->shouldReceive('compensate')->once();
    
    $paymentStep = Mockery::mock(ReservePaymentStep::class);
    $paymentStep->shouldReceive('execute')->andThrow(new PaymentException('Declined'));
    
    $saga->execute('ord_123', [...]);
    
    // Verify compensation called
});
```

## Monitoring & Observability

### Distributed Tracing
```php
// Add trace context to events
class TracedEventBus implements EventBus
{
    public function publish(Event ...$events): void
    {
        $traceId = request()->header('X-Trace-ID') ?? Str::uuid();
        $spanId = Str::random(16);
        
        foreach ($events as $event) {
            $event->metadata['trace_id'] = $traceId;
            $event->metadata['span_id'] = $spanId;
            $event->metadata['parent_span_id'] = request()->header('X-Span-ID');
        }
        
        $this->inner->publish(...$events);
    }
}

// Consumer extracts trace context
class TracedEventHandler
{
    public function handle(Event $event, callable $next): void
    {
        $traceId = $event->metadata['trace_id'] ?? Str::uuid();
        $spanId = Str::random(16);
        
        $span = $this->tracer->startSpan(
            "handle.{$event->eventType}",
            ['trace_id' => $traceId, 'span_id' => $spanId]
        );
        
        try {
            $next($event);
            $span->setStatus(SpanStatus::OK);
        } catch (\Throwable $e) {
            $span->setStatus(SpanStatus::ERROR, $e->getMessage());
            throw $e;
        } finally {
            $span->end();
        }
    }
}
```

### Metrics
```php
// Prometheus metrics
class EventMetrics
{
    public function __construct(
        private Counter $eventsPublished,
        private Counter $eventsConsumed,
        private Histogram $eventProcessingDuration,
        private Counter $eventFailures,
    ) {}
    
    public function recordPublished(string $eventType): void
    {
        $this->eventsPublished->inc(['event_type' => $eventType]);
    }
    
    public function recordConsumed(string $eventType, float $duration, bool $success): void
    {
        $this->eventsConsumed->inc(['event_type' => $eventType, 'success' => $success ? 'true' : 'false']);
        $this->eventProcessingDuration->observe($duration, ['event_type' => $eventType]);
        if (!$success) {
            $this->eventFailures->inc(['event_type' => $eventType]);
        }
    }
}
```