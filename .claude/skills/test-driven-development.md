---
name: test-driven-development
description: Test-Driven Development patterns - red-green-refactor cycle, test organization, test doubles, property-based testing, and TDD for legacy code
---

# Test-Driven Development Skill

## Purpose
Complete TDD implementation patterns - red-green-refactor cycle, test organization, test doubles (mocks/stubs/fakes), property-based testing, and strategies for legacy code.

## TDD Cycle

### Red-Green-Refactor
```php
// 1. RED: Write failing test
// tests/Unit/Domain/CalculatorTest.php
class CalculatorTest extends TestCase
{
    public function test_adds_two_numbers(): void
    {
        $calculator = new Calculator();
        
        $result = $calculator->add(2, 3);
        
        $this->assertEquals(5, $result);
    }
}

// 2. GREEN: Make it pass (minimal implementation)
// src/Domain/Calculator.php
class Calculator
{
    public function add(int $a, int $b): int
    {
        return $a + $b;
    }
}

// 3. REFACTOR: Improve design while keeping tests green
// Add edge cases, improve naming, extract methods, etc.
```

### Test Structure (Arrange-Act-Assert)
```php
class SaleServiceTest extends TestCase
{
    public function test_completes_sale_with_valid_payment(): void
    {
        // ARRANGE
        $sale = SaleFactory::createPending(['total' => 10000]);
        $payment = PaymentFactory::create(['amount' => 10000, 'type' => 'cash']);
        
        $inventoryService = Mockery::mock(InventoryService::class);
        $inventoryService->shouldReceive('reserve')->andReturn(true);
        
        $paymentGateway = Mockery::mock(PaymentGateway::class);
        $paymentGateway->shouldReceive('process')->andReturn(new PaymentResult(true, 'txn_123'));
        
        $service = new SaleService($inventoryService, $paymentGateway);
        
        // ACT
        $result = $service->completeSale($sale, $payment);
        
        // ASSERT
        $this->assertTrue($result->isSuccess());
        $this->assertEquals('completed', $sale->fresh()->status);
        $this->assertEquals('txn_123', $sale->fresh()->transaction_id);
    }
}
```

## Test Organization

### Directory Structure
```
tests/
├── Unit/                    # Fast, isolated unit tests
│   ├── Domain/
│   │   ├── CalculatorTest.php
│   │   ├── MoneyTest.php
│   │   └── VatCalculatorTest.php
│   ├── Application/
│   │   ├── SaleServiceTest.php
│   │   └── InventoryServiceTest.php
│   └── Infrastructure/
│       ├── RepositoryTest.php
│       └── ExternalApiClientTest.php
├── Integration/             # Tests with real dependencies
│   ├── Database/
│   │   ├── SaleRepositoryTest.php
│   │   └── ProductRepositoryTest.php
│   ├── Http/
│   │   ├── SaleControllerTest.php
│   │   └── ProductControllerTest.php
│   └── Messaging/
│       └── EventHandlerTest.php
├── Feature/                 # End-to-end feature tests
│   ├── CheckoutTest.php
│   ├── InventoryAdjustmentTest.php
│   └── ReturnProcessTest.php
├── Contract/                # Consumer-driven contract tests
│   └── PaymentGatewayContractTest.php
├── Architecture/            # Architecture rule tests
│   └── LayerDependenciesTest.php
└── Support/
    ├── Factories/
    │   ├── SaleFactory.php
    │   └── ProductFactory.php
    ├── Traits/
    │   ├── RefreshDatabase.php
    │   └── MocksExternalServices.php
    └── Helpers/
        └── TestHelpers.php
```

### Base Test Case
```php
// tests/TestCase.php
abstract class TestCase extends \Illuminate\Foundation\Testing\TestCase
{
    use RefreshDatabase;
    use MocksExternalServices;
    
    protected function setUp(): void
    {
        parent::setUp();
        
        // Seed deterministic test data
        $this->seedTestData();
        
        // Freeze time for consistent tests
        Carbon::setTestNow(Carbon::parse('2024-01-15 10:00:00'));
    }
    
    protected function tearDown(): void
    {
        Mockery::close();
        Carbon::setTestNow();
        
        parent::tearDown();
    }
    
    private function seedTestData(): void
    {
        // Create standard test users
        $this->admin = User::factory()->admin()->create();
        $this->cashier = User::factory()->cashier()->create();
        $this->manager = User::factory()->manager()->create();
        
        // Create standard products
        $this->product = Product::factory()->create([
            'price' => 10000, // ₱100.00
            'tax_rate' => TaxRate::VAT_12,
        ]);
    }
}
```

## Test Doubles

### Mocks (Behavior Verification)
```php
// Using Mockery
class PaymentServiceTest extends TestCase
{
    public function test_processes_payment_and_emits_event(): void
    {
        $gateway = Mockery::mock(PaymentGateway::class);
        $eventDispatcher = Mockery::mock(EventDispatcher::class);
        
        // Expect specific calls
        $gateway->shouldReceive('charge')
            ->once()
            ->with(10000, 'php', Mockery::type('array'))
            ->andReturn(new ChargeResult(true, 'ch_123', null));
        
        $eventDispatcher->shouldReceive('dispatch')
            ->once()
            ->with(Mockery::on(function ($event) {
                return $event instanceof PaymentCompleted 
                    && $event->amount === 10000;
            }));
        
        $service = new PaymentService($gateway, $eventDispatcher);
        $result = $service->process(10000, 'php', ['customer_id' => 1]);
        
        $this->assertTrue($result->success);
    }
}
```

### Stubs (State Verification)
```php
// Using stubs for external API
class ExchangeRateServiceTest extends TestCase
{
    public function test_returns_cached_rate_when_available(): void
    {
        // Stub the HTTP client
        $httpClient = new class implements HttpClientInterface {
            public function get(string $url, array $options = []): Response
            {
                return new Response(200, [], json_encode([
                    'rates' => ['PHP' => 56.50],
                    'timestamp' => time(),
                ]));
            }
        };
        
        $cache = Mockery::mock(CacheInterface::class);
        $cache->shouldReceive('get')->with('fx:USD:PHP')->andReturn(null);
        $cache->shouldReceive('set')->once();
        
        $service = new ExchangeRateService($httpClient, $cache);
        $rate = $service->getRate('USD', 'PHP');
        
        $this->assertEquals(56.50, $rate);
    }
}
```

### Fakes (Working Implementations)
```php
// In-memory fake for testing
class FakeEventStore implements EventStoreInterface
{
    private array $events = [];
    private array $subscriptions = [];
    
    public function append(string $stream, array $events): void
    {
        foreach ($events as $event) {
            $this->events[] = array_merge($event, ['stream' => $stream]);
        }
    }
    
    public function get(string $stream, int $from = 0): array
    {
        return array_filter($this->events, fn($e) => $e['stream'] === $stream);
    }
    
    public function subscribe(string $stream, callable $handler): void
    {
        $this->subscriptions[$stream][] = $handler;
    }
    
    // Test helper
    public function getAllEvents(): array
    {
        return $this->events;
    }
    
    public function clear(): void
    {
        $this->events = [];
    }
}

// Usage
class EventSourcingTest extends TestCase
{
    public function test_appends_events_to_stream(): void
    {
        $store = new FakeEventStore();
        $aggregate = new OrderAggregate($store);
        
        $aggregate->placeOrder(['product_id' => 1, 'quantity' => 2]);
        
        $events = $store->get('order-1');
        $this->assertCount(1, $events);
        $this->assertEquals('OrderPlaced', $events[0]['type']);
    }
}
```

### Spies (Recording Interactions)
```php
class SpyEmailService implements EmailServiceInterface
{
    public array $sentEmails = [];
    public int $sendCount = 0;
    public ?Throwable $lastError = null;
    
    public function send(Email $email): void
    {
        $this->sendCount++;
        $this->sentEmails[] = $email;
    }
    
    public function assertSentTo(string $email): void
    {
        $this->assertTrue(
            collect($this->sentEmails)->contains(fn($e) => $e->to === $email),
            "Expected email to be sent to {$email}"
        );
    }
    
    public function assertSentCount(int $count): void
    {
        $this->assertEquals($count, $this->sendCount);
    }
}

// Usage
class OrderNotificationTest extends TestCase
{
    public function test_sends_confirmation_email(): void
    {
        $spy = new SpyEmailService();
        $service = new OrderService($spy);
        
        $service->placeOrder($order);
        
        $spy->assertSentTo('customer@example.com');
        $spy->assertSentCount(1);
        $this->assertStringContainsString('Order Confirmed', $spy->sentEmails[0]->subject);
    }
}
```

## Property-Based Testing

### Using RapidCheck (PHP)
```php
// tests/Property/MoneyPropertyTest.php
use RapidCheck\RapidCheck;
use RapidCheck\Gen;

class MoneyPropertyTest extends TestCase
{
    public function test_addition_is_commutative(): void
    {
        RapidCheck::check(function (int $a, int $b) {
            $moneyA = Money::fromCents($a);
            $moneyB = Money::fromCents($b);
            
            $result1 = $moneyA->add($moneyB);
            $result2 = $moneyB->add($moneyA);
            
            $this->assertEquals($result1->getCents(), $result2->getCents());
        });
    }
    
    public function test_allocation_preserves_total(): void
    {
        RapidCheck::check(function (int $total, array $ratios) {
            if ($total <= 0 || empty($ratios)) return;
            
            $money = Money::fromCents($total);
            $parts = $money->allocate($ratios);
            
            $sum = array_reduce($parts, fn($carry, $p) => $carry + $p->getCents(), 0);
            $this->assertEquals($total, $sum);
        });
    }
    
    public function test_vat_calculation_roundtrip(): void
    {
        RapidCheck::check(function (int $netAmount) {
            if ($netAmount <= 0) return;
            
            $calculator = new VatCalculator(0.12);
            $vat = $calculator->calculateVat(Money::fromCents($netAmount));
            $gross = Money::fromCents($netAmount)->add($vat);
            
            $reverse = $calculator->calculateNetFromGross($gross);
            
            // Allow 1 cent rounding difference
            $this->assertLessThanOrEqual(1, abs($netAmount - $reverse->getCents()));
        });
    }
}
```

## TDD for Legacy Code

### Strangler Fig Pattern
```php
// Legacy code
class LegacyOrderProcessor
{
    public function process(array $data): array
    {
        // 500 lines of spaghetti code
        // Direct SQL, global state, no tests
    }
}

// Step 1: Create characterization tests
class LegacyOrderProcessorTest extends TestCase
{
    public function test_processes_standard_order(): void
    {
        $processor = new LegacyOrderProcessor();
        
        $result = $processor->process([
            'customer_id' => 1,
            'items' => [['product_id' => 1, 'qty' => 2]],
            'payment' => ['type' => 'cash', 'amount' => 50000],
        ]);
        
        // Capture current behavior (don't assert correctness yet)
        $this->assertIsArray($result);
        $this->assertArrayHasKey('order_id', $result);
        $this->assertArrayHasKey('status', $result);
        
        // Save as golden master
        file_put_contents(__DIR__ . '/golden/standard_order.json', json_encode($result));
    }
}

// Step 2: Extract small piece with TDD
class NewPricingCalculator
{
    public function calculate(array $items): Money
    {
        // TDD this from scratch
    }
}

// Step 3: Delegate from legacy
class LegacyOrderProcessor
{
    public function __construct(
        private NewPricingCalculator $pricingCalculator
    ) {}
    
    public function process(array $data): array
    {
        // ... old code ...
        $total = $this->pricingCalculator->calculate($data['items']);
        // ... rest of old code ...
    }
}
```

### Seam Identification
```php
// Before: Hard to test
class OrderController
{
    public function store(Request $request)
    {
        $order = Order::create($request->all());
        Mail::to($order->customer->email)->send(new OrderConfirmation($order));
        return $order;
    }
}

// After: Introduce seams
class OrderController
{
    public function __construct(
        private OrderRepository $orders,
        private EmailService $emailService,
    ) {}
    
    public function store(Request $request)
    {
        $order = $this->orders->create($request->validated());
        $this->emailService->sendConfirmation($order);
        return $order;
    }
}

// Now testable with fakes/mocks
```

## Test Data Management

### Factories
```php
// tests/Support/Factories/SaleFactory.php
class SaleFactory
{
    public static function createPending(array $overrides = []): Sale
    {
        return Sale::factory()->create(array_merge([
            'status' => 'pending',
            'subtotal' => 10000,
            'tax_amount' => 1200,
            'total_amount' => 11200,
            'cashier_id' => 1,
        ], $overrides));
    }
    
    public static function createCompleted(array $overrides = []): Sale
    {
        return self::createPending(array_merge([
            'status' => 'completed',
            'paid_amount' => 11200,
            'change_amount' => 0,
            'completed_at' => now(),
        ], $overrides));
    }
    
    public static function createWithItems(int $itemCount = 3, array $overrides = []): Sale
    {
        $sale = self::createPending($overrides);
        
        SaleItem::factory()->count($itemCount)->create([
            'sale_id' => $sale->id,
        ]);
        
        return $sale->fresh();
    }
}
```

### Builders for Complex Objects
```php
// tests/Support/Builders/SaleBuilder.php
class SaleBuilder
{
    private array $data = [
        'status' => 'pending',
        'subtotal' => 0,
        'tax_amount' => 0,
        'total_amount' => 0,
        'items' => [],
        'payments' => [],
    ];
    
    public function withCustomer(Customer $customer): self
    {
        $this->data['customer_id'] = $customer->id;
        return $this;
    }
    
    public function withItems(array $items): self
    {
        $this->data['items'] = $items;
        $this->recalculateTotals();
        return $this;
    }
    
    public function withPayment(Payment $payment): self
    {
        $this->data['payments'][] = $payment;
        return $this;
    }
    
    public function completed(): self
    {
        $this->data['status'] = 'completed';
        $this->data['completed_at'] = now();
        return $this;
    }
    
    public function build(): Sale
    {
        $sale = Sale::create(collect($this->data)->except(['items', 'payments'])->toArray());
        
        foreach ($this->data['items'] as $item) {
            SaleItem::create(array_merge($item, ['sale_id' => $sale->id]));
        }
        
        foreach ($this->data['payments'] as $payment) {
            Payment::create(array_merge($payment, ['sale_id' => $sale->id]));
        }
        
        return $sale->fresh();
    }
    
    private function recalculateTotals(): void
    {
        $subtotal = collect($this->data['items'])->sum(fn($i) => $i['unit_price'] * $i['quantity']);
        $tax = $subtotal * 0.12;
        $this->data['subtotal'] = $subtotal;
        $this->data['tax_amount'] = $tax;
        $this->data['total_amount'] = $subtotal + $tax;
    }
}

// Usage
$sale = (new SaleBuilder())
    ->withCustomer($customer)
    ->withItems([
        ['product_id' => 1, 'quantity' => 2, 'unit_price' => 5000],
        ['product_id' => 2, 'quantity' => 1, 'unit_price' => 10000],
    ])
    ->withPayment(['type' => 'cash', 'amount' => 22400])
    ->completed()
    ->build();
```

## Running Tests

### Parallel Testing
```yaml
# .github/workflows/test.yml
jobs:
  test:
    strategy:
      matrix:
        php: ['8.1', '8.2', '8.3']
        dependency-version: ['lowest', 'stable']
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: shivammathur/setup-php@v2
        with:
          php-version: ${{ matrix.php }}
      - run: composer update --${{ matrix.dependency-version }} --prefer-dist
      - run: ./vendor/bin/paratest --processes=4 --runner=PHPUnit
```

### Test Coverage
```bash
# Generate coverage
./vendor/bin/phpunit --coverage-html coverage --coverage-clover clover.xml

# Enforce minimum coverage
./vendor/bin/phpunit --coverage-text --coverage-filter=src --min-coverage=80
```

```xml
<!-- phpunit.xml -->
<coverage processUncoveredFiles="true">
    <include>
        <directory suffix=".php">./src</directory>
    </include>
    <exclude>
        <directory>./src/Infrastructure/External</directory>
    </exclude>
    <report>
        <clover outputFile="clover.xml"/>
        <html outputDirectory="coverage"/>
        <text outputFile="php://stdout" showUncoveredFiles="true"/>
    </report>
</coverage>
```

## Mutation Testing

```bash
# Install Infection
composer require --dev infection/infection

# Run mutation testing
./vendor/bin/infection --min-msi=80 --min-covered-msi=90 --threads=4
```

```json
// infection.json5
{
    "source": "src",
    "mutators": {
        "all": true
    },
    "excludes": [
        "*/Migrations/*",
        "*/Tests/*"
    ],
    "min-msi": 80,
    "min-covered-msi": 90,
    "threads": 4,
    "log-verbosity": "all"
}
```