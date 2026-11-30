---
name: clean-architecture
description: Clean Architecture principles, layers, dependency rule, and implementation patterns for maintainable software
---

# Clean Architecture Skill

## Purpose
Implementation guide for Clean Architecture — separation of concerns, dependency inversion, testability, and framework independence.

## Core Principles

### The Dependency Rule
> **Inner layers must not know about outer layers. Dependencies point inward.**

```
┌─────────────────────────────────────────────────────────────┐
│                    EXTERNAL INTERFACES                       │
│  (Web, CLI, API, DB, Queue, Email, Files, 3rd Party APIs)   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼ (Adapters)
┌─────────────────────────────────────────────────────────────┐
│                    INTERFACE ADAPTERS                        │
│  (Controllers, Presenters, Gateways, Repositories Impl)     │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼ (Use Cases)
┌─────────────────────────────────────────────────────────────┐
│                    APPLICATION BUSINESS RULES                │
│  (Use Cases / Interactors, DTOs, Ports/Interfaces)          │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼ (Entities)
┌─────────────────────────────────────────────────────────────┐
│                    ENTERPRISE BUSINESS RULES                 │
│  (Entities, Domain Events, Value Objects, Domain Services)  │
└─────────────────────────────────────────────────────────────┘
```

### Layer Responsibilities

| Layer | Responsibility | Examples |
|-------|---------------|----------|
| **Entities** | Core business logic, rules, invariants | `Order`, `Product`, `Customer`, `Money`, `OrderStatus` |
| **Use Cases** | Application-specific orchestration | `CreateOrder`, `ProcessPayment`, `GenerateReport` |
| **Interface Adapters** | Convert data for external agents | Controllers, Presenters, Repository Implementations |
| **External Interfaces** | Frameworks, DB, UI, External Services | Laravel, PostgreSQL, React, Stripe API, SMTP |

## Project Structure

```
src/
├── Domain/                     # Enterprise Business Rules
│   ├── Entity/
│   │   ├── Order.php
│   │   ├── Product.php
│   │   └── Customer.php
│   ├── ValueObject/
│   │   ├── Money.php
│   │   ├── Email.php
│   │   └── OrderNumber.php
│   ├── Event/
│   │   ├── OrderCreated.php
│   │   └── OrderCancelled.php
│   ├── Service/
│   │   └── PricingService.php
│   └── Exception/
│       └── InsufficientStockException.php
│
├── Application/                # Application Business Rules
│   ├── UseCase/
│   │   ├── CreateOrder/
│   │   │   ├── CreateOrderUseCase.php
│   │   │   ├── CreateOrderRequest.php
│   │   │   ├── CreateOrderResponse.php
│   │   │   └── CreateOrderPresenter.php
│   │   └── ProcessPayment/
│   ├── Port/                   # Interfaces (Ports)
│   │   ├── OrderRepository.php
│   │   ├── PaymentGateway.php
│   │   ├── InventoryService.php
│   │   └── EventPublisher.php
│   ├── DTO/
│   │   └── OrderDTO.php
│   └── Event/
│       └── OrderEventHandler.php
│
├── Infrastructure/             # Interface Adapters + External
│   ├── Persistence/
│   │   ├── Eloquent/
│   │   │   ├── OrderEloquentRepository.php
│   │   │   └── Models/
│   │   └── Doctrine/
│   ├── Api/
│   │   ├── Controllers/
│   │   │   └── OrderController.php
│   │   ├── Request/
│   │   └── Resource/
│   ├── Queue/
│   │   └── Jobs/
│   ├── Mail/
│   │   └── Notifications/
│   └── External/
│       ├── StripePaymentGateway.php
│       └── SendGridMailer.php
│
└── Shared/                     # Cross-cutting
    ├── Kernel/
    │   └── ApplicationServiceProvider.php
    └── Support/
```

## Domain Layer (Pure PHP, No Framework)

### Entities
```php
// src/Domain/Entity/Order.php
namespace App\Domain\Entity;

use App\Domain\ValueObject\Money;
use App\Domain\ValueObject\OrderNumber;
use App\Domain\Enum\OrderStatus;
use App\Domain\Exception\InvalidOrderStateException;
use Doctrine\Common\Collections\ArrayCollection;
use Doctrine\Common\Collections\Collection;

class Order
{
    private string $id;
    private OrderNumber $orderNumber;
    private Customer $customer;
    private OrderStatus $status = OrderStatus::PENDING;
    private Money $subtotal;
    private Money $discountAmount;
    private Money $taxAmount;
    private Money $shippingAmount;
    private Money $totalAmount;
    private \DateTimeImmutable $createdAt;
    private ?\DateTimeImmutable $confirmedAt = null;
    private ?\DateTimeImmutable $cancelledAt = null;
    private ?string $cancellationReason = null;
    
    /** @var Collection<int, OrderItem> */
    private Collection $items;

    public function __construct(
        Customer $customer,
        OrderNumber $orderNumber,
        Money $shippingAmount = null
    ) {
        $this->id = (string) \Ramsey\Uuid\Uuid::uuid4();
        $this->customer = $customer;
        $this->orderNumber = $orderNumber;
        $this->items = new ArrayCollection();
        $this->createdAt = new \DateTimeImmutable();
        $this->subtotal = new Money(0, $customer->getCurrency());
        $this->discountAmount = new Money(0, $customer->getCurrency());
        $this->taxAmount = new Money(0, $customer->getCurrency());
        $this->shippingAmount = $shippingAmount ?? new Money(0, $customer->getCurrency());
        $this->totalAmount = new Money(0, $customer->getCurrency());
    }

    public function addItem(Product $product, int $quantity, Money $unitPrice): void
    {
        $this->assertCanModify();
        
        $existingItem = $this->items->filter(
            fn (OrderItem $item) => $item->getProduct()->getId() === $product->getId()
        )->first();

        if ($existingItem) {
            $existingItem->increaseQuantity($quantity);
        } else {
            $this->items->add(new OrderItem($product, $quantity, $unitPrice));
        }
        
        $this->recalculateTotals();
    }

    public function removeItem(string $productId): void
    {
        $this->assertCanModify();
        
        $item = $this->items->filter(
            fn (OrderItem $item) => $item->getProduct()->getId() === $productId
        )->first();
        
        if ($item) {
            $this->items->removeElement($item);
            $this->recalculateTotals();
        }
    }

    public function confirm(): void
    {
        if ($this->status !== OrderStatus::PENDING) {
            throw new InvalidOrderStateException('Only pending orders can be confirmed');
        }
        if ($this->items->isEmpty()) {
            throw new InvalidOrderStateException('Cannot confirm empty order');
        }
        
        $this->status = OrderStatus::CONFIRMED;
        $this->confirmedAt = new \DateTimeImmutable();
        
        // Raise domain event
        $this->recordEvent(new OrderConfirmed($this));
    }

    public function cancel(string $reason): void
    {
        if (!$this->status->canTransitionTo(OrderStatus::CANCELLED)) {
            throw new InvalidOrderStateException(
                "Cannot cancel order in status {$this->status->value}"
            );
        }
        
        $this->status = OrderStatus::CANCELLED;
        $this->cancelledAt = new \DateTimeImmutable();
        $this->cancellationReason = $reason;
        
        $this->recordEvent(new OrderCancelled($this, $reason));
    }

    public function applyDiscount(Money $discount): void
    {
        $this->assertCanModify();
        
        if ($discount->isNegative()) {
            throw new \InvalidArgumentException('Discount cannot be negative');
        }
        if ($discount->greaterThan($this->subtotal)) {
            throw new \InvalidArgumentException('Discount cannot exceed subtotal');
        }
        
        $this->discountAmount = $discount;
        $this->recalculateTotals();
    }

    private function recalculateTotals(): void
    {
        $this->subtotal = $this->items->reduce(
            fn (Money $carry, OrderItem $item) => $carry->add($item->getTotalPrice()),
            new Money(0, $this->customer->getCurrency())
        );
        
        $taxable = $this->subtotal->subtract($this->discountAmount);
        $this->taxAmount = $this->calculateTax($taxable);
        $this->totalAmount = $taxable->add($this->taxAmount)->add($this->shippingAmount);
    }

    private function calculateTax(Money $taxable): Money
    {
        // Tax logic here or delegate to domain service
        $rate = $this->customer->isTaxExempt() ? 0 : 0.12; // 12% VAT
        return $taxable->multiply($rate);
    }

    private function assertCanModify(): void
    {
        if ($this->status !== OrderStatus::PENDING) {
            throw new InvalidOrderStateException('Order cannot be modified');
        }
    }

    // Getters
    public function getId(): string { return $this->id; }
    public function getOrderNumber(): OrderNumber { return $this->orderNumber; }
    public function getCustomer(): Customer { return $this->customer; }
    public function getStatus(): OrderStatus { return $this->status; }
    public function getItems(): Collection { return $this->items; }
    public function getSubtotal(): Money { return $this->subtotal; }
    public function getTotalAmount(): Money { return $this->totalAmount; }
    public function getCreatedAt(): \DateTimeImmutable { return $this->createdAt; }
}
```

### Value Objects
```php
// src/Domain/ValueObject/Money.php
namespace App\Domain\ValueObject;

use Brick\Money\Money as BrickMoney;
use Brick\Money\Currency;
use InvalidArgumentException;

final class Money
{
    private BrickMoney $money;

    private function __construct(BrickMoney $money)
    {
        $this->money = $money;
    }

    public static function fromInt(int $amount, string $currency = 'PHP'): self
    {
        return new self(BrickMoney::of($currency, $amount)->withScale(2));
    }

    public static function fromFloat(float $amount, string $currency = 'PHP'): self
    {
        return new self(BrickMoney::of($currency, (string) $amount));
    }

    public static function zero(string $currency = 'PHP'): self
    {
        return new self(BrickMoney::zero($currency));
    }

    public function add(Money $other): self
    {
        $this->assertSameCurrency($other);
        return new self($this->money->plus($other->money));
    }

    public function subtract(Money $other): self
    {
        $this->assertSameCurrency($other);
        return new self($this->money->minus($other->money));
    }

    public function multiply(float $multiplier): self
    {
        return new self($this->money->multipliedBy($multiplier));
    }

    public function greaterThan(Money $other): bool
    {
        $this->assertSameCurrency($other);
        return $this->money->isGreaterThan($other->money);
    }

    public function isNegative(): bool
    {
        return $this->money->isNegative();
    }

    public function getAmount(): int
    {
        return $this->money->getAmount()->toInt();
    }

    public function getCurrency(): string
    {
        return $this->money->getCurrency()->getCurrencyCode();
    }

    public function formatted(): string
    {
        return $this->money->formatTo(2);
    }

    public function equals(Money $other): bool
    {
        return $this->money->isEqualTo($other->money);
    }

    private function assertSameCurrency(Money $other): void
    {
        if (!$this->money->getCurrency()->equals($other->money->getCurrency())) {
            throw new InvalidArgumentException('Currency mismatch');
        }
    }
}
```

### Domain Events
```php
// src/Domain/Event/OrderCreated.php
namespace App\Domain\Event;

use App\Domain\Entity\Order;
use DateTimeImmutable;

final readonly class OrderCreated
{
    public function __construct(
        public Order $order,
        public DateTimeImmutable $occurredAt = new DateTimeImmutable(),
    ) {}
}
```

### Domain Services
```php
// src/Domain/Service/PricingService.php
namespace App\Domain\Service;

use App\Domain\Entity\Product;
use App\Domain\Entity\Customer;
use App\Domain\ValueObject\Money;

interface PricingService
{
    public function getPrice(Product $product, Customer $customer): Money;
    public function getBulkPrice(Product $product, int $quantity, Customer $customer): Money;
}

// src/Domain/Service/StandardPricingService.php
final class StandardPricingService implements PricingService
{
    public function getPrice(Product $product, Customer $customer): Money
    {
        $basePrice = $product->getBasePrice();
        
        if ($customer->hasTradeDiscount()) {
            return $basePrice->multiply(1 - $customer->getTradeDiscountRate());
        }
        
        return $basePrice;
    }

    public function getBulkPrice(Product $product, int $quantity, Customer $customer): Money
    {
        $price = $this->getPrice($product, $customer);
        
        if ($quantity >= 100) return $price->multiply(0.85);
        if ($quantity >= 50) return $price->multiply(0.90);
        if ($quantity >= 10) return $price->multiply(0.95);
        
        return $price;
    }
}
```

## Application Layer (Use Cases)

### Ports (Interfaces)
```php
// src/Application/Port/OrderRepository.php
namespace App\Application\Port;

use App\Domain\Entity\Order;
use App\Domain\ValueObject\OrderNumber;

interface OrderRepository
{
    public function save(Order $order): void;
    public function findById(string $id): ?Order;
    public function findByOrderNumber(OrderNumber $orderNumber): ?Order;
    public function findByCustomerId(string $customerId, int $limit = 50): array;
    public function findByStatus(string $status, int $limit = 50): array;
}
```

```php
// src/Application/Port/PaymentGateway.php
namespace App\Application\Port;

use App\Domain\ValueObject\Money;

interface PaymentGateway
{
    public function charge(string $customerId, Money $amount, string $description): PaymentResult;
    public function refund(string $transactionId, Money $amount): RefundResult;
    public function getPaymentMethod(string $customerId): ?PaymentMethod;
}

final readonly class PaymentResult
{
    public function __construct(
        public bool $success,
        public string $transactionId,
        public ?string $errorMessage = null,
    ) {}
}
```

### Use Case (Interactor)
```php
// src/Application/UseCase/CreateOrder/CreateOrderUseCase.php
namespace App\Application\UseCase\CreateOrder;

use App\Application\Port\OrderRepository;
use App\Application\Port\InventoryService;
use App\Application\Port\EventPublisher;
use App\Domain\Entity\Order;
use App\Domain\Entity\Customer;
use App\Domain\Entity\Product;
use App\Domain\Service\PricingService;
use App\Domain\ValueObject\Money;
use App\Domain\ValueObject\OrderNumber;
use App\Domain\Exception\InsufficientStockException;

final class CreateOrderUseCase
{
    public function __construct(
        private OrderRepository $orderRepository,
        private InventoryService $inventoryService,
        private PricingService $pricingService,
        private EventPublisher $eventPublisher,
    ) {}

    public function execute(CreateOrderRequest $request): CreateOrderResponse
    {
        // 1. Get aggregates
        $customer = $this->getCustomer($request->customerId);
        
        // 2. Validate inventory
        $this->validateStock($request->items);
        
        // 3. Create order entity
        $order = new Order($customer, new OrderNumber());
        
        // 4. Add items with pricing
        foreach ($request->items as $itemDto) {
            $product = $this->getProduct($itemDto->productId);
            $price = $this->pricingService->getPrice($product, $customer);
            $order->addItem($product, $itemDto->quantity, $price);
        }
        
        // 5. Apply discount if provided
        if ($request->discountCode) {
            $discount = $this->calculateDiscount($request->discountCode, $order->getSubtotal());
            $order->applyDiscount($discount);
        }
        
        // 6. Persist
        $this->orderRepository->save($order);
        
        // 7. Reserve inventory
        $this->inventoryService->reserve($order);
        
        // 8. Publish events
        $this->eventPublisher->publish($order->pullEvents());
        
        return new CreateOrderResponse($order);
    }

    private function validateStock(array $items): void
    {
        foreach ($items as $item) {
            if (!$this->inventoryService->hasStock($item->productId, $item->quantity)) {
                throw new InsufficientStockException($item->productId);
            }
        }
    }
}
```

### Request/Response DTOs
```php
// src/Application/UseCase/CreateOrder/CreateOrderRequest.php
namespace App\Application\UseCase\CreateOrder;

use App\Domain\ValueObject\Money;

final readonly class CreateOrderRequest
{
    public function __construct(
        public string $customerId,
        public array $items, // [['productId' => '', 'quantity' => 1]]
        public ?string $discountCode = null,
        public ?string $shippingAddressId = null,
        public ?string $notes = null,
    ) {
        if (empty($this->items)) {
            throw new \InvalidArgumentException('Order must have at least one item');
        }
    }
}

// src/Application/UseCase/CreateOrder/CreateOrderResponse.php
final readonly class CreateOrderResponse
{
    public function __construct(
        public string $orderId,
        public string $orderNumber,
        public Money $totalAmount,
        public string $status,
    ) {}

    public static function fromOrder(Order $order): self
    {
        return new self(
            orderId: $order->getId(),
            orderNumber: $order->getOrderNumber()->getValue(),
            totalAmount: $order->getTotalAmount(),
            status: $order->getStatus()->value,
        );
    }
}
```

### Presenter (Output Port)
```php
// src/Application/UseCase/CreateOrder/CreateOrderPresenter.php
namespace App\Application\UseCase\CreateOrder;

interface CreateOrderPresenter
{
    public function present(CreateOrderResponse $response): void;
    public function presentError(\Throwable $error): void;
}

// src/Infrastructure/Api/Presenter/JsonCreateOrderPresenter.php
namespace App\Infrastructure\Api\Presenter;

use App\Application\UseCase\CreateOrder\CreateOrderPresenter;
use App\Application\UseCase\CreateOrder\CreateOrderResponse;
use Symfony\Component\HttpFoundation\JsonResponse;

final class JsonCreateOrderPresenter implements CreateOrderPresenter
{
    private ?JsonResponse $response = null;

    public function present(CreateOrderResponse $response): void
    {
        $this->response = new JsonResponse([
            'success' => true,
            'data' => [
                'order_id' => $response->orderId,
                'order_number' => $response->orderNumber,
                'total_amount' => $response->totalAmount->formatted(),
                'status' => $response->status,
            ],
        ], 201);
    }

    public function presentError(\Throwable $error): void
    {
        $statusCode = match (true) {
            $error instanceof \InvalidArgumentException => 400,
            $error instanceof InsufficientStockException => 409,
            default => 500,
        };
        
        $this->response = new JsonResponse([
            'success' => false,
            'error' => [
                'code' => $error::class,
                'message' => $error->getMessage(),
            ],
        ], $statusCode);
    }

    public function getResponse(): JsonResponse
    {
        return $this->response ?? new JsonResponse(['error' => 'No response'], 500);
    }
}
```

## Infrastructure Layer (Adapters)

### Repository Implementation
```php
// src/Infrastructure/Persistence/Eloquent/OrderEloquentRepository.php
namespace App\Infrastructure\Persistence\Eloquent;

use App\Application\Port\OrderRepository;
use App\Domain\Entity\Order;
use App\Domain\ValueObject\OrderNumber;
use App\Models\OrderModel;
use App\Models\OrderItemModel;

final class OrderEloquentRepository implements OrderRepository
{
    public function save(Order $order): void
    {
        \DB::transaction(function () use ($order) {
            $model = OrderModel::updateOrCreate(
                ['id' => $order->getId()],
                [
                    'order_number' => $order->getOrderNumber()->getValue(),
                    'customer_id' => $order->getCustomer()->getId(),
                    'status' => $order->getStatus()->value,
                    'subtotal' => $order->getSubtotal()->getAmount(),
                    'discount_amount' => $order->getDiscountAmount()->getAmount(),
                    'tax_amount' => $order->getTaxAmount()->getAmount(),
                    'shipping_amount' => $order->getShippingAmount()->getAmount(),
                    'total_amount' => $order->getTotalAmount()->getAmount(),
                    'confirmed_at' => $order->getConfirmedAt(),
                    'cancelled_at' => $order->getCancelledAt(),
                    'cancellation_reason' => $order->getCancellationReason(),
                ]
            );
            
            // Sync items
            $existingItemIds = $model->items->pluck('id')->toArray();
            $newItemIds = [];
            
            foreach ($order->getItems() as $item) {
                $itemModel = OrderItemModel::updateOrCreate(
                    ['id' => $item->getId() ?? null],
                    [
                        'order_id' => $model->id,
                        'product_id' => $item->getProduct()->getId(),
                        'quantity' => $item->getQuantity(),
                        'unit_price' => $item->getUnitPrice()->getAmount(),
                        'total_price' => $item->getTotalPrice()->getAmount(),
                    ]
                );
                $newItemIds[] = $itemModel->id;
            }
            
            // Delete removed items
            OrderItemModel::whereIn('id', array_diff($existingItemIds, $newItemIds))->delete();
        });
    }

    public function findById(string $id): ?Order
    {
        $model = OrderModel::with(['items.product', 'customer'])->find($id);
        return $model ? $this->hydrate($model) : null;
    }

    private function hydrate(OrderModel $model): Order
    {
        // Reconstruct entity from persistence model
        // Use OrderFactory or hydrator
        return OrderHydrator::hydrate($model);
    }
}
```

### External Service Adapter
```php
// src/Infrastructure/External/StripePaymentGateway.php
namespace App\Infrastructure\External;

use App\Application\Port\PaymentGateway;
use App\Domain\ValueObject\Money;
use Stripe\StripeClient;
use Stripe\Exception\ApiErrorException;

final class StripePaymentGateway implements PaymentGateway
{
    public function __construct(
        private StripeClient $stripe,
    ) {}

    public function charge(string $customerId, Money $amount, string $description): PaymentResult
    {
        try {
            $paymentIntent = $this->stripe->paymentIntents->create([
                'amount' => $amount->getAmount(),
                'currency' => strtolower($amount->getCurrency()),
                'customer' => $customerId,
                'description' => $description,
                'automatic_payment_methods' => ['enabled' => true],
            ]);
            
            return new PaymentResult(
                success: $paymentIntent->status === 'succeeded',
                transactionId: $paymentIntent->id,
            );
        } catch (ApiErrorException $e) {
            return new PaymentResult(
                success: false,
                transactionId: '',
                errorMessage: $e->getMessage(),
            );
        }
    }
}
```

## Wiring (Dependency Injection)

### Service Provider
```php
// src/Shared/Kernel/ApplicationServiceProvider.php
namespace App\Shared\Kernel;

use Illuminate\Support\ServiceProvider;
use App\Application\Port\OrderRepository;
use App\Application\Port\PaymentGateway;
use App\Application\Port\InventoryService;
use App\Application\Port\EventPublisher;
use App\Application\UseCase\CreateOrder\CreateOrderUseCase;
use App\Infrastructure\Persistence\Eloquent\OrderEloquentRepository;
use App\Infrastructure\External\StripePaymentGateway;
use App\Infrastructure\Queue\InventoryServiceImpl;
use App\Infrastructure\Event\LaravelEventPublisher;

class ApplicationServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Ports → Adapters
        $this->app->bind(OrderRepository::class, OrderEloquentRepository::class);
        $this->app->bind(PaymentGateway::class, StripePaymentGateway::class);
        $this->app->bind(InventoryService::class, InventoryServiceImpl::class);
        $this->app->bind(EventPublisher::class, LaravelEventPublisher::class);
        
        // Domain Services
        $this->app->singleton(PricingService::class, StandardPricingService::class);
        
        // Use Cases
        $this->app->singleton(CreateOrderUseCase::class, fn ($app) => new CreateOrderUseCase(
            $app->make(OrderRepository::class),
            $app->make(InventoryService::class),
            $app->make(PricingService::class),
            $app->make(EventPublisher::class),
        ));
    }
}
```

### Controller (Input Adapter)
```php
// src/Infrastructure/Api/Controller/OrderController.php
namespace App\Infrastructure\Api\Controller;

use App\Application\UseCase\CreateOrder\CreateOrderUseCase;
use App\Application\UseCase\CreateOrder\CreateOrderRequest;
use App\Application\UseCase\CreateOrder\CreateOrderPresenter;
use App\Infrastructure\Api\Request\CreateOrderApiRequest;
use Symfony\Component\HttpFoundation\JsonResponse;

final class OrderController
{
    public function __construct(
        private CreateOrderUseCase $createOrderUseCase,
    ) {}

    public function store(CreateOrderApiRequest $request, CreateOrderPresenter $presenter): JsonResponse
    {
        $command = new CreateOrderRequest(
            customerId: $request->user()->customer_id,
            items: $request->validated('items'),
            discountCode: $request->validated('discount_code'),
            shippingAddressId: $request->validated('shipping_address_id'),
            notes: $request->validated('notes'),
        );
        
        $this->createOrderUseCase->execute($command);
        
        return $presenter->getResponse();
    }
}
```

## Testing Strategy

### Unit Tests (Domain)
```php
// tests/Domain/OrderTest.php
namespace Tests\Domain;

use App\Domain\Entity\Order;
use App\Domain\Entity\Customer;
use App\Domain\Entity\Product;
use App\Domain\ValueObject\Money;
use App\Domain\Enum\OrderStatus;
use PHPUnit\Framework\TestCase;

class OrderTest extends TestCase
{
    public function test_can_create_order_with_items(): void
    {
        $customer = $this->createCustomer();
        $product = $this->createProduct('PROD-001', Money::fromInt(10000)); // ₱100
        
        $order = new Order($customer, new OrderNumber());
        $order->addItem($product, 2, Money::fromInt(10000));
        
        $this->assertEquals(2, $order->getItems()->count());
        $this->assertEquals(Money::fromInt(20000), $order->getSubtotal());
        $this->assertEquals(OrderStatus::PENDING, $order->getStatus());
    }
    
    public function test_cannot_modify_confirmed_order(): void
    {
        $order = $this->createConfirmedOrder();
        
        $this->expectException(InvalidOrderStateException::class);
        $order->addItem($this->createProduct(), 1, Money::fromInt(1000));
    }
    
    public function test_cancel_sets_correct_status_and_records_event(): void
    {
        $order = $this->createPendingOrder();
        $order->cancel('Customer requested');
        
        $this->assertEquals(OrderStatus::CANCELLED, $order->getStatus());
        $this->assertNotNull($order->getCancelledAt());
        $this->assertEquals('Customer requested', $order->getCancellationReason());
    }
}
```

### Integration Tests (Use Cases)
```php
// tests/Application/CreateOrderUseCaseTest.php
namespace Tests\Application;

use App\Application\UseCase\CreateOrder\CreateOrderUseCase;
use App\Application\UseCase\CreateOrder\CreateOrderRequest;
use App\Domain\Entity\Customer;
use App\Domain\Entity\Product;
use Tests\TestCase;

class CreateOrderUseCaseTest extends TestCase
{
    public function test_creates_order_and_publishes_event(): void
    {
        $customer = Customer::factory()->create();
        $product = Product::factory()->create(['stock' => 100]);
        
        $request = new CreateOrderRequest(
            customerId: $customer->getId(),
            items: [['productId' => $product->getId(), 'quantity' => 2]],
        );
        
        $response = $this->app->make(CreateOrderUseCase::class)->execute($request);
        
        $this->assertNotEmpty($response->orderId);
        $this->assertEquals('pending', $response->status);
        
        // Verify event published
        $this->assertEventDispatched(OrderCreated::class);
    }
}
```

## Benefits

1. **Testability**: Domain logic pure PHP, no framework mocking
2. **Flexibility**: Swap Laravel → Symfony, MySQL → PostgreSQL, Stripe → Paddle
3. **Maintainability**: Clear boundaries, single responsibility
4. **Team Scaling**: Teams own vertical slices (Domain + Use Case + Adapter)
5. **Framework Updates**: Business logic unaffected by Laravel version changes

## When to Use

| Project Size | Recommendation |
|--------------|----------------|
| Small (< 10 models) | Standard Laravel (Controllers + Services) |
| Medium (10-50 models) | Modular Laravel + Service Layer |
| Large (> 50 models) | Clean Architecture + Domain-Driven Design |
| Multi-team | Clean Architecture + Module Boundaries |