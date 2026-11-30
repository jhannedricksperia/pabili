---
name: laravel-architecture
description: Laravel application architecture patterns, best practices, and scalable code organization
---

# Laravel Architecture Skill

## Purpose
Guidelines for building maintainable, scalable Laravel applications using modern patterns (PHP 8.2+, Laravel 11+).

## Project Structure

### Modular/Domain-Driven Structure
```
app/
├── Http/
│   ├── Controllers/
│   │   ├── Api/           # API controllers
│   │   ├── Web/           # Web controllers
│   │   └── Concerns/      # Traits for controller logic
│   ├── Middleware/
│   ├── Requests/          # Form Requests
│   └── Resources/         # API Resources
├── Models/
│   ├── Concerns/          # Model traits
│   ├── Relations/         # Relationship classes
│   └── Scopes/            # Query scopes
├── Services/              # Business logic (domain services)
│   ├── Contracts/         # Interfaces
│   └── Implementations/
├── Actions/               # Single-responsibility actions
├── Events/                # Domain events
├── Listeners/             # Event listeners
├── Jobs/                  # Queued jobs
├── Notifications/         # Notifications
├── Policies/              # Authorization
├── Rules/                 # Validation rules
├── Enums/                 # PHP 8.1+ enums
├── DTOs/                  # Data Transfer Objects
├── Exceptions/            # Custom exceptions
├── Support/               # Helpers, macros, facades
└── Providers/             # Service providers
```

### Domain Module Alternative (for large apps)
```
app/
├── Modules/
│   ├── Sales/
│   │   ├── Models/
│   │   ├── Services/
│   │   ├── Actions/
│   │   ├── Events/
│   │   ├── Jobs/
│   │   ├── Http/
│   │   │   ├── Controllers/
│   │   │   ├── Requests/
│   │   │   └── Resources/
│   │   ├── Policies/
│   │   ├── Database/
│   │   │   ├── Migrations/
│   │   │   ├── Seeders/
│   │   │   └── Factories/
│   │   └── Tests/
│   ├── Inventory/
│   ├── Customers/
│   └── Accounting/
├── Core/                  # Shared kernel
└── Providers/
```

## Core Patterns

### Service Layer (Domain Services)
```php
// app/Services/Contracts/OrderService.php
namespace App\Services\Contracts;

interface OrderService
{
    public function create(CreateOrderDTO $dto): Order;
    public function calculateTotals(Order $order): OrderTotals;
    public function applyDiscount(Order $order, DiscountCode $code): Order;
    public function confirm(Order $order): void;
    public function cancel(Order $order, string $reason): void;
}

// app/Services/Implementations/OrderServiceImpl.php
namespace App\Services\Implementations;

use App\Services\Contracts\OrderService;
use App\DTOs\CreateOrderDTO;
use App\Models\Order;
use App\Models\OrderItem;
use App\Events\OrderCreated;
use App\Events\OrderConfirmed;
use App\Exceptions\InsufficientStockException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class OrderServiceImpl implements OrderService
{
    public function __construct(
        protected InventoryService $inventory,
        protected PricingService $pricing,
        protected TaxService $tax,
    ) {}

    public function create(CreateOrderDTO $dto): Order
    {
        return DB::transaction(function () use ($dto) {
            // Validate stock
            foreach ($dto->items as $item) {
                if (!$this->inventory->hasStock($item->productId, $item->quantity)) {
                    throw new InsufficientStockException($item->productId);
                }
            }

            // Create order
            $order = Order::create([
                'order_number' => 'ORD-' . Str::upper(Str::random(8)),
                'customer_id' => $dto->customerId,
                'status' => Order::STATUS_PENDING,
                'currency' => $dto->currency ?? 'PHP',
                'notes' => $dto->notes,
            ]);

            // Create items
            foreach ($dto->items as $itemDto) {
                $product = Product::findOrFail($itemDto->productId);
                $price = $this->pricing->getPrice($product, $dto->customerId);
                
                OrderItem::create([
                    'order_id' => $order->id,
                    'product_id' => $product->id,
                    'variant_id' => $itemDto->variantId,
                    'quantity' => $itemDto->quantity,
                    'unit_price' => $price,
                    'total_price' => $price * $itemDto->quantity,
                ]);
            }

            // Calculate totals
            $this->calculateTotals($order);

            // Reserve inventory
            $this->inventory->reserve($order);

            // Fire event
            OrderCreated::dispatch($order);

            return $order->load(['items.product', 'customer']);
        });
    }

    public function calculateTotals(Order $order): OrderTotals
    {
        $subtotal = $order->items->sum('total_price');
        $discount = $order->discount_amount ?? 0;
        $taxable = $subtotal - $discount;
        $tax = $this->tax->calculate($taxable, $order->customer->tax_exempt);
        $total = $taxable + $tax + ($order->shipping_amount ?? 0);

        $order->update([
            'subtotal' => $subtotal,
            'discount_amount' => $discount,
            'tax_amount' => $tax,
            'total_amount' => $total,
        ]);

        return new OrderTotals($subtotal, $discount, $tax, $total);
    }

    public function confirm(Order $order): void
    {
        if ($order->status !== Order::STATUS_PENDING) {
            throw new InvalidOrderStateException('Only pending orders can be confirmed');
        }

        DB::transaction(function () use ($order) {
            $this->inventory->commitReservation($order);
            $order->update(['status' => Order::STATUS_CONFIRMED, 'confirmed_at' => now()]);
            OrderConfirmed::dispatch($order);
        });
    }
}
```

### Action Classes (Single Responsibility)
```php
// app/Actions/Orders/CreateOrderAction.php
namespace App\Actions\Orders;

use App\DTOs\CreateOrderDTO;
use App\Models\Order;
use App\Services\Contracts\OrderService;
use Lorisleiva\Actions\Concerns\AsAction;

class CreateOrderAction
{
    use AsAction;

    public function __construct(
        protected OrderService $orderService
    ) {}

    public function handle(CreateOrderDTO $dto): Order
    {
        return $this->orderService->create($dto);
    }

    // For controller usage
    public function asController(CreateOrderRequest $request): Order
    {
        return $this->handle($request->toDTO());
    }

    // For job usage
    public function asJob(CreateOrderJob $job): Order
    {
        return $this->handle($job->dto);
    }
}
```

### DTOs (Data Transfer Objects)
```php
// app/DTOs/CreateOrderDTO.php
namespace App\DTOs;

use App\Enums\OrderStatus;
use Illuminate\Support\Collection;

readonly class CreateOrderDTO
{
    public function __construct(
        public int $customerId,
        public Collection $items, // Collection<OrderItemDTO>
        public ?string $currency = 'PHP',
        public ?string $notes = null,
        public ?int $shippingAddressId = null,
        public ?int $billingAddressId = null,
    ) {}

    public static function fromRequest(array $data): self
    {
        return new self(
            customerId: $data['customer_id'],
            items: collect($data['items'])->map(fn ($item) => OrderItemDTO::fromArray($item)),
            currency: $data['currency'] ?? 'PHP',
            notes: $data['notes'] ?? null,
            shippingAddressId: $data['shipping_address_id'] ?? null,
            billingAddressId: $data['billing_address_id'] ?? null,
        );
    }
}

// app/DTOs/OrderItemDTO.php
readonly class OrderItemDTO
{
    public function __construct(
        public int $productId,
        public int $quantity,
        public ?int $variantId = null,
        public ?array $modifiers = null,
    ) {}

    public static function fromArray(array $data): self
    {
        return new self(
            productId: $data['product_id'],
            quantity: $data['quantity'],
            variantId: $data['variant_id'] ?? null,
            modifiers: $data['modifiers'] ?? null,
        );
    }
}
```

### Enums (PHP 8.1+)
```php
// app/Enums/OrderStatus.php
namespace App\Enums;

enum OrderStatus: string
{
    case PENDING = 'pending';
    case CONFIRMED = 'confirmed';
    case PROCESSING = 'processing';
    case SHIPPED = 'shipped';
    case DELIVERED = 'delivered';
    case CANCELLED = 'cancelled';
    case REFUNDED = 'refunded';
    case PARTIALLY_REFUNDED = 'partially_refunded';

    public function label(): string
    {
        return match($this) {
            self::PENDING => 'Pending',
            self::CONFIRMED => 'Confirmed',
            self::PROCESSING => 'Processing',
            self::SHIPPED => 'Shipped',
            self::DELIVERED => 'Delivered',
            self::CANCELLED => 'Cancelled',
            self::REFUNDED => 'Refunded',
            self::PARTIALLY_REFUNDED => 'Partially Refunded',
        };
    }

    public function color(): string
    {
        return match($this) {
            self::PENDING => 'warning',
            self::CONFIRMED, self::PROCESSING => 'info',
            self::SHIPPED => 'primary',
            self::DELIVERED => 'success',
            self::CANCELLED, self::REFUNDED, self::PARTIALLY_REFUNDED => 'error',
        };
    }

    public function canTransitionTo(self $newStatus): bool
    {
        return match($this) {
            self::PENDING => in_array($newStatus, [self::CONFIRMED, self::CANCELLED]),
            self::CONFIRMED => in_array($newStatus, [self::PROCESSING, self::CANCELLED]),
            self::PROCESSING => in_array($newStatus, [self::SHIPPED, self::CANCELLED]),
            self::SHIPPED => in_array($newStatus, [self::DELIVERED]),
            self::DELIVERED => in_array($newStatus, [self::REFUNDED, self::PARTIALLY_REFUNDED]),
            default => false,
        };
    }
}
```

### API Resources
```php
// app/Http/Resources/OrderResource.php
namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'order_number' => $this->order_number,
            'status' => $this->status->value,
            'status_label' => $this->status->label(),
            'status_color' => $this->status->color(),
            'currency' => $this->currency,
            'subtotal' => $this->subtotal,
            'discount_amount' => $this->discount_amount,
            'tax_amount' => $this->tax_amount,
            'shipping_amount' => $this->shipping_amount,
            'total_amount' => $this->total_amount,
            'formatted' => [
                'subtotal' => $this->formatMoney($this->subtotal),
                'total' => $this->formatMoney($this->total_amount),
            ],
            'items' => OrderItemResource::collection($this->whenLoaded('items')),
            'customer' => new CustomerResource($this->whenLoaded('customer')),
            'shipping_address' => new AddressResource($this->whenLoaded('shippingAddress')),
            'billing_address' => new AddressResource($this->whenLoaded('billingAddress')),
            'can_cancel' => $this->status->canTransitionTo(OrderStatus::CANCELLED),
            'can_refund' => in_array($this->status, [OrderStatus::DELIVERED, OrderStatus::SHIPPED]),
            'created_at' => $this->created_at?->toISOString(),
            'confirmed_at' => $this->confirmed_at?->toISOString(),
        ];
    }

    protected function formatMoney(int $amount): string
    {
        return number_format($amount / 100, 2, '.', ',') . ' ' . $this->currency;
    }
}

// Collection resource
class OrderCollection extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'data' => OrderResource::collection($this->resource),
            'meta' => [
                'total' => $this->total(),
                'per_page' => $this->perPage(),
                'current_page' => $this->currentPage(),
                'last_page' => $this->lastPage(),
            ],
            'links' => [
                'first' => $this->url(1),
                'last' => $this->url($this->lastPage()),
                'prev' => $this->previousPageUrl(),
                'next' => $this->nextPageUrl(),
            ],
        ];
    }
}
```

### Form Requests
```php
// app/Http/Requests/CreateOrderRequest.php
namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use App\DTOs\CreateOrderDTO;
use App\Rules\ValidProductStock;

class CreateOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()->can('create', Order::class);
    }

    public function rules(): array
    {
        return [
            'customer_id' => ['required', 'integer', 'exists:customers,id'],
            'currency' => ['sometimes', 'string', 'size:3', 'in:PHP,USD'],
            'notes' => ['nullable', 'string', 'max:1000'],
            'shipping_address_id' => ['nullable', 'integer', 'exists:addresses,id'],
            'billing_address_id' => ['nullable', 'integer', 'exists:addresses,id'],
            'items' => ['required', 'array', 'min:1', 'max:100'],
            'items.*.product_id' => ['required', 'integer', 'exists:products,id', new ValidProductStock()],
            'items.*.quantity' => ['required', 'integer', 'min:1', 'max:999'],
            'items.*.variant_id' => ['nullable', 'integer', 'exists:product_variants,id'],
            'items.*.modifiers' => ['nullable', 'array'],
        ];
    }

    public function toDTO(): CreateOrderDTO
    {
        return CreateOrderDTO::fromRequest($this->validated());
    }

    protected function prepareForValidation(): void
    {
        $this->merge([
            'customer_id' => $this->user()->customer_id ?? $this->customer_id,
        ]);
    }
}
```

### Policies
```php
// app/Policies/OrderPolicy.php
namespace App\Policies;

use App\Models\User;
use App\Models\Order;

class OrderPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->hasPermission('orders.view');
    }

    public function view(User $user, Order $order): bool
    {
        return $user->hasPermission('orders.view') 
            && ($user->isAdmin() || $user->id === $order->customer_id || $user->branch_id === $order->branch_id);
    }

    public function create(User $user): bool
    {
        return $user->hasPermission('orders.create');
    }

    public function update(User $user, Order $order): bool
    {
        return $user->hasPermission('orders.update')
            && $order->status->canTransitionTo(OrderStatus::CONFIRMED)
            && ($user->isAdmin() || $user->branch_id === $order->branch_id);
    }

    public function cancel(User $user, Order $order): bool
    {
        return $user->hasPermission('orders.cancel')
            && $order->status->canTransitionTo(OrderStatus::CANCELLED)
            && ($user->isAdmin() || $user->branch_id === $order->branch_id);
    }

    public function refund(User $user, Order $order): bool
    {
        return $user->hasPermission('orders.refund')
            && in_array($order->status, [OrderStatus::DELIVERED, OrderStatus::SHIPPED])
            && ($user->isAdmin() || $user->branch_id === $order->branch_id);
    }
}
```

## Database Patterns

### Migrations
```php
// database/migrations/2024_01_15_000001_create_orders_table.php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('order_number', 20)->unique();
            $table->foreignId('customer_id')->constrained()->restrictOnDelete();
            $table->foreignId('branch_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete(); // Staff who created
            $table->enum('status', array_column(OrderStatus::cases(), 'value'))->default(OrderStatus::PENDING->value);
            $table->string('currency', 3)->default('PHP');
            $table->unsignedBigInteger('subtotal')->default(0);
            $table->unsignedBigInteger('discount_amount')->default(0);
            $table->unsignedBigInteger('tax_amount')->default(0);
            $table->unsignedBigInteger('shipping_amount')->default(0);
            $table->unsignedBigInteger('total_amount')->default(0);
            $table->text('notes')->nullable();
            $table->foreignId('shipping_address_id')->nullable()->constrained('addresses')->nullOnDelete();
            $table->foreignId('billing_address_id')->nullable()->constrained('addresses')->nullOnDelete();
            $table->timestamp('confirmed_at')->nullable();
            $table->timestamp('shipped_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->string('cancellation_reason')->nullable();
            $table->softDeletes();
            $table->timestamps();

            $table->index(['customer_id', 'status']);
            $table->index(['branch_id', 'status', 'created_at']);
            $table->index('order_number');
        });
    }
};
```

### Model with Casts & Scopes
```php
// app/Models/Order.php
namespace App\Models;

use App\Enums\OrderStatus;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Order extends Model
{
    use SoftDeletes;

    protected $fillable = [
        'order_number', 'customer_id', 'branch_id', 'user_id',
        'status', 'currency', 'subtotal', 'discount_amount',
        'tax_amount', 'shipping_amount', 'total_amount',
        'notes', 'shipping_address_id', 'billing_address_id',
        'confirmed_at', 'shipped_at', 'delivered_at', 'cancelled_at',
        'cancellation_reason',
    ];

    protected function casts(): array
    {
        return [
            'status' => OrderStatus::class,
            'subtotal' => 'integer',
            'discount_amount' => 'integer',
            'tax_amount' => 'integer',
            'shipping_amount' => 'integer',
            'total_amount' => 'integer',
        ];
    }

    // Relationships
    public function customer(): BelongsTo { return $this->belongsTo(Customer::class); }
    public function branch(): BelongsTo { return $this->belongsTo(Branch::class); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function items(): HasMany { return $this->hasMany(OrderItem::class); }
    public function shippingAddress(): BelongsTo { return $this->belongsTo(Address::class, 'shipping_address_id'); }
    public function billingAddress(): BelongsTo { return $this->belongsTo(Address::class, 'billing_address_id'); }
    public function payments(): HasMany { return $this->hasMany(Payment::class); }
    public function refunds(): HasMany { return $this->hasMany(Refund::class); }

    // Scopes
    public function scopePending(Builder $query): Builder { return $query->where('status', OrderStatus::PENDING); }
    public function scopeConfirmed(Builder $query): Builder { return $query->where('status', OrderStatus::CONFIRMED); }
    public function scopeForBranch(Builder $query, int $branchId): Builder { return $query->where('branch_id', $branchId); }
    public function scopeRecent(Builder $query, int $days = 30): Builder { return $query->where('created_at', '>=', now()->subDays($days)); }
    public function scopeSearch(Builder $query, string $term): Builder {
        return $query->where(function ($q) use ($term) {
            $q->where('order_number', 'like', "%{$term}%")
              ->orWhereHas('customer', fn ($cq) => $cq->where('name', 'like', "%{$term}%"));
        });
    }

    // Accessors
    protected function formattedTotal(): Attribute
    {
        return Attribute::make(get: fn () => number_format($this->total_amount / 100, 2, '.', ',') . ' ' . $this->currency);
    }
}
```

## Event-Driven Architecture

### Events
```php
// app/Events/OrderCreated.php
namespace App\Events;

use App\Models\Order;
use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class OrderCreated
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public function __construct(
        public Order $order,
        public bool $sendNotification = true,
    ) {}
}

// app/Events/OrderStatusChanged.php
class OrderStatusChanged
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public function __construct(
        public Order $order,
        public OrderStatus $fromStatus,
        public OrderStatus $toStatus,
    ) {}
}
```

### Listeners
```php
// app/Listeners/SendOrderConfirmation.php
namespace App\Listeners;

use App\Events\OrderCreated;
use App\Notifications\OrderConfirmationNotification;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Queue\InteractsWithQueue;

class SendOrderConfirmation implements ShouldQueue
{
    use InteractsWithQueue;

    public function handle(OrderCreated $event): void
    {
        if ($event->sendNotification) {
            $event->order->customer->notify(new OrderConfirmationNotification($event->order));
        }
    }
}

// app/Listeners/UpdateInventoryOnOrder.php
class UpdateInventoryOnOrder implements ShouldQueue
{
    use InteractsWithQueue;

    public function __construct(protected InventoryService $inventory) {}

    public function handle(OrderConfirmed $event): void
    {
        $this->inventory->commitReservation($event->order);
    }
}
```

### Event Service Provider
```php
// app/Providers/EventServiceProvider.php
protected $listen = [
    OrderCreated::class => [
        SendOrderConfirmation::class,
        LogOrderActivity::class,
    ],
    OrderConfirmed::class => [
        UpdateInventoryOnOrder::class,
        GenerateInvoice::class,
        NotifyWarehouse::class,
    ],
    OrderCancelled::class => [
        ReleaseInventoryReservation::class,
        ProcessRefund::class,
    ],
];
```

## Jobs & Queues

### Job Classes
```php
// app/Jobs/GenerateInvoiceJob.php
namespace App\Jobs;

use App\Models\Order;
use App\Services\Contracts\InvoiceService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;

class GenerateInvoiceJob implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function __construct(
        public Order $order,
        public int $retryCount = 0,
    ) {}

    public function handle(InvoiceService $invoiceService): void
    {
        $invoiceService->generateForOrder($this->order);
    }

    public function tags(): array
    {
        return ['invoice', 'order:' . $this->order->id];
    }

    public function backoff(): array
    {
        return [10, 30, 60, 300]; // seconds
    }
}
```

## Testing

### Feature Tests
```php
// tests/Feature/Orders/CreateOrderTest.php
namespace Tests\Feature\Orders;

use App\Models\Customer;
use App\Models\Product;
use App\Models\User;
use Tests\TestCase;
use Illuminate\Foundation\Testing\RefreshDatabase;

class CreateOrderTest extends TestCase
{
    use RefreshDatabase;

    public function test_can_create_order_with_valid_data(): void
    {
        $user = User::factory()->create(['customer_id' => Customer::factory()->create()->id]);
        $product = Product::factory()->create(['stock_quantity' => 100]);

        $response = $this->actingAs($user)
            ->postJson('/api/orders', [
                'customer_id' => $user->customer_id,
                'items' => [
                    ['product_id' => $product->id, 'quantity' => 2],
                ],
            ]);

        $response->assertCreated()
            ->assertJsonStructure([
                'id', 'order_number', 'status', 'total_amount',
                'items' => [['id', 'product_id', 'quantity', 'unit_price']],
            ]);

        $this->assertDatabaseHas('orders', [
            'customer_id' => $user->customer_id,
            'status' => 'pending',
        ]);
    }

    public function test_cannot_create_order_with_insufficient_stock(): void
    {
        $user = User::factory()->create();
        $product = Product::factory()->create(['stock_quantity' => 1]);

        $response = $this->actingAs($user)
            ->postJson('/api/orders', [
                'customer_id' => $user->customer_id,
                'items' => [
                    ['product_id' => $product->id, 'quantity' => 5],
                ],
            ]);

        $response->assertUnprocessable()
            ->assertJsonValidationErrors(['items.0.product_id']);
    }
}
```

### Pest Tests (Modern Alternative)
```php
// tests/Feature/Orders/CreateOrderTest.php
use App\Models\Customer;
use App\Models\Product;
use App\Models\User;
use function Pest\Laravel\{actingAs, postJson};

it('creates an order with valid data', function () {
    $user = User::factory()->create(['customer_id' => Customer::factory()->create()->id]);
    $product = Product::factory()->create(['stock_quantity' => 100]);

    $response = actingAs($user)->postJson('/api/orders', [
        'customer_id' => $user->customer_id,
        'items' => [['product_id' => $product->id, 'quantity' => 2]],
    ]);

    $response->assertCreated()
        ->assertJsonStructure([
            'id', 'order_number', 'status', 'total_amount',
            'items' => [['id', 'product_id', 'quantity', 'unit_price']],
        ]);
});

it('rejects order with insufficient stock', function () {
    $user = User::factory()->create();
    $product = Product::factory()->create(['stock_quantity' => 1]);

    $response = actingAs($user)->postJson('/api/orders', [
        'customer_id' => $user->customer_id,
        'items' => [['product_id' => $product->id, 'quantity' => 5]],
    ]);

    $response->assertUnprocessable()
        ->assertJsonValidationErrors(['items.0.product_id']);
});
```

## Performance Optimization

### Eager Loading
```php
// In controller
$orders = Order::with([
    'items.product.category',
    'customer',
    'payments',
    'shippingAddress',
])
    ->forBranch($branchId)
    ->recent()
    ->paginate(25);
```

### Query Optimization
```php
// Use select for large datasets
$orders = Order::select('id', 'order_number', 'status', 'total_amount', 'created_at')
    ->withCount('items')
    ->forBranch($branchId)
    ->paginate(50);

// Chunk for large exports
Order::forBranch($branchId)
    ->chunkById(500, function ($orders) use ($writer) {
        foreach ($orders as $order) {
            $writer->writeRow($order->toExportArray());
        }
    });
```

### Caching
```php
// Cache expensive computations
$totals = Cache::tags(['orders', "branch:{$branchId}"])
    ->remember("daily-totals:{$date}", 3600, function () use ($branchId, $date) {
        return Order::forBranch($branchId)
            ->whereDate('created_at', $date)
            ->sum('total_amount');
    });
```

## Deployment & Operations

### Horizon for Queue Monitoring
```bash
# Install
composer require laravel/horizon

# Publish assets
php artisan horizon:install

# Configure supervisors in config/horizon.php
'environments' => [
    'production' => [
        'supervisor-default' => [
            'connection' => 'redis',
            'queue' => ['default', 'high', 'low'],
            'balance' => 'auto',
            'processes' => 10,
            'tries' => 3,
            'timeout' => 60,
        ],
        'supervisor-invoices' => [
            'connection' => 'redis',
            'queue' => ['invoices'],
            'processes' => 3,
            'tries' => 5,
            'timeout' => 300,
        ],
    ],
],
```

### Octane for High Performance
```bash
# Install
composer require laravel/octane

# Install Swoole/RoadRunner
php artisan octane:install --server=swoole

# Run
php artisan octane:start --workers=8 --task-workers=4
```

## Security

### Rate Limiting
```php
// routes/api.php
RateLimiter::for('api', function (Request $request) {
    return Limit::perMinute(60)->by($request->user()?->id ?: $request->ip());
});

RateLimiter::for('login', function (Request $request) {
    return Limit::perMinute(5)->by($request->ip());
});

Route::middleware('throttle:api')->group(function () {
    // API routes
});

Route::post('/login', [AuthController::class, 'login'])
    ->middleware('throttle:login');
```

### Input Sanitization
```php
// app/Http/Middleware/SanitizeInput.php
namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class SanitizeInput
{
    public function handle(Request $request, Closure $next)
    {
        $request->merge([
            'input' => $this->sanitize($request->all()),
        ]);
        return $next($request);
    }

    protected function sanitize(array $input): array
    {
        return array_map(function ($value) {
            if (is_string($value)) {
                return strip_tags(trim($value));
            }
            if (is_array($value)) {
                return $this->sanitize($value);
            }
            return $value;
        }, $input);
    }
}
```