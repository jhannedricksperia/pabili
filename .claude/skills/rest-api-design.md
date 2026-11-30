---
name: rest-api-design
description: RESTful API design principles, conventions, versioning, pagination, error handling, and OpenAPI documentation
---

# REST API Design Skill

## Purpose
Standards for designing consistent, predictable, and evolvable REST APIs following industry best practices.

## Design Principles

### Resource-Oriented
- **Nouns, not verbs**: `/orders` not `/createOrder`
- **Plural collections**: `/customers`, `/products`, `/orders`
- **Hierarchical relationships**: `/customers/{id}/orders`, `/orders/{id}/items`
- **Sub-resources for complex queries**: `/orders?status=pending&customer_id=123`

### HTTP Methods
| Method | Collection (`/orders`) | Member (`/orders/{id}`) |
|--------|------------------------|-------------------------|
| `GET` | List (200) | Retrieve (200) |
| `POST` | Create (201) | — (405) |
| `PUT` | Replace all (200) | Replace (200) |
| `PATCH` | — (405) | Partial update (200) |
| `DELETE` | Delete all (204) | Delete (204) |

### Status Codes
| Code | Meaning | Usage |
|------|---------|-------|
| `200` | OK | Successful GET, PUT, PATCH |
| `201` | Created | Successful POST (return resource) |
| `204` | No Content | Successful DELETE, PUT/PATCH (no body) |
| `400` | Bad Request | Invalid JSON, validation errors |
| `401` | Unauthorized | Missing/invalid auth |
| `403` | Forbidden | Authenticated but not authorized |
| `404` | Not Found | Resource doesn't exist |
| `409` | Conflict | Duplicate, state conflict |
| `422` | Unprocessable Entity | Semantic validation errors |
| `429` | Too Many Requests | Rate limited |
| `500` | Internal Server Error | Unexpected errors |
| `503` | Service Unavailable | Maintenance, downstream failure |

## URL Conventions

### Naming
```bash
# ✅ Good
GET    /api/v1/customers
GET    /api/v1/customers/123
POST   /api/v1/customers
PATCH  /api/v1/customers/123
DELETE /api/v1/customers/123
GET    /api/v1/customers/123/orders
GET    /api/v1/orders?customer_id=123&status=pending

# ❌ Bad
GET    /api/v1/getCustomers
POST   /api/v1/createCustomer
GET    /api/v1/customer/123
DELETE /api/v1/deleteCustomer/123
```

### Query Parameters
```bash
# Filtering
GET /orders?status=pending&customer_id=123&date_from=2024-01-01

# Sorting
GET /orders?sort=-created_at,total_amount

# Pagination
GET /orders?page=2&per_page=25

# Field selection (sparse fieldsets)
GET /orders?fields=id,order_number,total_amount,status

# Include relationships
GET /orders?include=customer,items.product
```

## Request/Response Format

### JSON Structure
```json
{
  "data": { },
  "meta": { },
  "links": { },
  "included": [ ]
}
```

### Single Resource Response
```json
{
  "data": {
    "id": "ord_abc123",
    "type": "order",
    "attributes": {
      "order_number": "ORD-2024-001234",
      "status": "confirmed",
      "currency": "PHP",
      "subtotal": 150000,
      "tax_amount": 18000,
      "shipping_amount": 5000,
      "total_amount": 173000,
      "formatted_total": "₱1,730.00",
      "notes": "Please deliver before 5pm",
      "created_at": "2024-01-15T10:30:00Z",
      "confirmed_at": "2024-01-15T10:31:00Z"
    },
    "relationships": {
      "customer": {
        "data": { "type": "customer", "id": "cus_456" }
      },
      "items": {
        "data": [
          { "type": "order_item", "id": "item_789" },
          { "type": "order_item", "id": "item_790" }
        ]
      }
    },
    "links": {
      "self": "https://api.example.com/v1/orders/ord_abc123"
    }
  },
  "included": [
    {
      "type": "customer",
      "id": "cus_456",
      "attributes": {
        "name": "Juan Dela Cruz",
        "email": "juan@example.com"
      }
    }
  ]
}
```

### Collection Response
```json
{
  "data": [
    { "id": "ord_1", "type": "order", "attributes": { ... } },
    { "id": "ord_2", "type": "order", "attributes": { ... } }
  ],
  "meta": {
    "total": 150,
    "per_page": 25,
    "current_page": 1,
    "last_page": 6,
    "from": 1,
    "to": 25
  },
  "links": {
    "first": "https://api.example.com/v1/orders?page=1",
    "last": "https://api.example.com/v1/orders?page=6",
    "prev": null,
    "next": "https://api.example.com/v1/orders?page=2"
  }
}
```

### Error Response (RFC 7807 / JSON:API)
```json
{
  "errors": [
    {
      "status": "422",
      "code": "VALIDATION_ERROR",
      "title": "Validation failed",
      "detail": "The quantity must be at least 1",
      "source": {
        "pointer": "/data/attributes/items/0/quantity"
      },
      "meta": {
        "field": "items.0.quantity",
        "rule": "min",
        "value": 0
      }
    }
  ]
}
```

```json
{
  "errors": [
    {
      "status": "409",
      "code": "INSUFFICIENT_STOCK",
      "title": "Insufficient stock",
      "detail": "Only 5 units available for product PROD-123",
      "meta": {
        "product_id": "PROD-123",
        "requested": 10,
        "available": 5
      }
    }
  ]
}
```

```json
{
  "errors": [
    {
      "status": "401",
      "code": "UNAUTHENTICATED",
      "title": "Authentication required",
      "detail": "Bearer token is missing or invalid"
    }
  ]
}
```

## Versioning

### URL Versioning (Recommended)
```bash
GET /api/v1/orders
GET /api/v2/orders
```

### Header Versioning (Alternative)
```bash
GET /api/orders
Accept: application/vnd.example.v1+json
Accept: application/vnd.example.v2+json
```

### Version Policy
- **Major versions** in URL (`v1`, `v2`) — breaking changes
- **Minor versions** via headers — additive changes
- **Sunset header** for deprecated versions:
  ```
  Sunset: Sat, 01 Jan 2025 00:00:00 GMT
  Link: <https://api.example.com/v2/orders>; rel="successor-version"
  ```

## Pagination

### Cursor-Based (Recommended for Large Datasets)
```bash
GET /orders?cursor=eyJpZCI6MTAwfQ==&limit=25
```

```json
{
  "data": [...],
  "meta": {
    "has_more": true,
    "next_cursor": "eyJpZCI6MTI1fQ=="
  },
  "links": {
    "next": "/orders?cursor=eyJpZCI6MTI1fQ==&limit=25"
  }
}
```

### Offset-Based (Simple, for Small Datasets)
```bash
GET /orders?page=2&per_page=25
```

```json
{
  "data": [...],
  "meta": {
    "total": 1000,
    "per_page": 25,
    "current_page": 2,
    "last_page": 40
  }
}
```

## Filtering, Sorting, Searching

### Filter Operators
```bash
# Exact match
?status=pending

# In list
?status=pending,confirmed,shipped

# Comparison
?total_amount[gte]=100000
?created_at[lte]=2024-12-31

# Range
?created_at[between]=2024-01-01,2024-12-31

# Null check
?shipped_at[null]=true
```

### Sorting
```bash
# Single field
?sort=created_at
?sort=-created_at  # descending

# Multiple fields
?sort=-status,created_at
```

### Full-Text Search
```bash
?q=search+terms
# or
?search=iphone 15
```

## Request Body Conventions

### Create (POST)
```json
{
  "data": {
    "type": "order",
    "attributes": {
      "customer_id": "cus_123",
      "currency": "PHP",
      "notes": "Gift wrap please",
      "shipping_address_id": "addr_456"
    },
    "relationships": {
      "items": {
        "data": [
          { "type": "order_item", "attributes": { "product_id": "prod_789", "quantity": 2 } },
          { "type": "order_item", "attributes": { "product_id": "prod_790", "quantity": 1 } }
        ]
      }
    }
  }
}
```

### Update (PATCH)
```json
{
  "data": {
    "type": "order",
    "id": "ord_abc123",
    "attributes": {
      "notes": "Updated: call before delivery",
      "shipping_address_id": "addr_789"
    }
  }
}
```

## Authentication & Authorization

### Bearer Token (JWT/OAuth2)
```bash
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

### API Key (Server-to-Server)
```bash
X-API-Key: sk_live_abc123...
```

### Permissions in Response
```json
{
  "data": {
    "id": "ord_123",
    "attributes": { ... },
    "meta": {
      "permissions": {
        "can_cancel": true,
        "can_refund": false,
        "can_edit": true
      }
    }
  }
}
```

## Rate Limiting

### Headers
```bash
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 99
X-RateLimit-Reset: 1705312800
Retry-After: 60  # When limited
```

### Exceeded Response (429)
```json
{
  "errors": [{
    "status": "429",
    "code": "RATE_LIMITED",
    "title": "Too many requests",
    "detail": "Rate limit exceeded. Try again in 60 seconds.",
    "meta": {
      "retry_after": 60,
      "limit": 100,
      "window": "1m"
    }
  }]
}
```

## OpenAPI / Swagger Documentation

### Minimal Spec
```yaml
openapi: 3.1.0
info:
  title: Pabili POS API
  version: 1.0.0
  description: API for Pabili Point of Sale System
servers:
  - url: https://api.pabili.com/v1
    description: Production
  - url: https://api-staging.pabili.com/v1
    description: Staging

components:
  securitySchemes:
    bearerAuth:
      type: http
      scheme: bearer
      bearerFormat: JWT
    apiKey:
      type: apiKey
      in: header
      name: X-API-Key

  schemas:
    Order:
      type: object
      required: [id, type, attributes]
      properties:
        id:
          type: string
          format: uuid
        type:
          type: string
          enum: [order]
        attributes:
          $ref: '#/components/schemas/OrderAttributes'
        relationships:
          $ref: '#/components/schemas/OrderRelationships'

    OrderAttributes:
      type: object
      properties:
        order_number:
          type: string
          pattern: '^ORD-\d{4}-\d{6}$'
        status:
          type: string
          enum: [pending, confirmed, processing, shipped, delivered, cancelled, refunded]
        currency:
          type: string
          pattern: '^[A-Z]{3}$'
        subtotal:
          type: integer
          minimum: 0
        total_amount:
          type: integer
          minimum: 0
        created_at:
          type: string
          format: date-time

    Error:
      type: object
      properties:
        errors:
          type: array
          items:
            $ref: '#/components/schemas/ErrorObject'

    ErrorObject:
      type: object
      required: [status, code, title, detail]
      properties:
        status: { type: string }
        code: { type: string }
        title: { type: string }
        detail: { type: string }
        source:
          type: object
          properties:
            pointer: { type: string, format: json-pointer }
        meta: { type: object }

paths:
  /orders:
    get:
      summary: List orders
      security: [{ bearerAuth: [] }]
      parameters:
        - $ref: '#/components/parameters/page'
        - $ref: '#/components/parameters/per_page'
        - $ref: '#/components/parameters/status'
        - $ref: '#/components/parameters/sort'
      responses:
        '200':
          description: List of orders
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/OrderCollection'
        '401':
          $ref: '#/components/responses/Unauthorized'

    post:
      summary: Create order
      security: [{ bearerAuth: [] }]
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/CreateOrderRequest'
      responses:
        '201':
          description: Order created
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/OrderResource'

  /orders/{id}:
    get:
      summary: Get order
      parameters:
        - $ref: '#/components/parameters/orderId'
      responses:
        '200':
          $ref: '#/components/schemas/OrderResource'
        '404':
          $ref: '#/components/responses/NotFound'

components:
  parameters:
    page:
      name: page
      in: query
      schema: { type: integer, minimum: 1, default: 1 }
    per_page:
      name: per_page
      in: query
      schema: { type: integer, minimum: 1, maximum: 100, default: 25 }
    status:
      name: status
      in: query
      schema: { type: string, enum: [pending, confirmed, processing, shipped, delivered, cancelled] }
    sort:
      name: sort
      in: query
      schema: { type: string, pattern: '^(-?[a-z_]+,?)+$' }
    orderId:
      name: id
      in: path
      required: true
      schema: { type: string, format: uuid }

  responses:
    Unauthorized:
      description: Unauthorized
      content:
        application/json:
          schema: { $ref: '#/components/schemas/Error' }
    NotFound:
      description: Not found
      content:
        application/json:
          schema: { $ref: '#/components/schemas/Error' }
```

## Laravel Implementation

### API Resources
```php
// app/Http/Resources/OrderResource.php
class OrderResource extends JsonResource
{
    public function toArray($request): array
    {
        return [
            'id' => $this->id,
            'type' => 'order',
            'attributes' => [
                'order_number' => $this->order_number,
                'status' => $this->status->value,
                'currency' => $this->currency,
                'subtotal' => $this->subtotal,
                'tax_amount' => $this->tax_amount,
                'shipping_amount' => $this->shipping_amount,
                'total_amount' => $this->total_amount,
                'formatted_total' => $this->formatted_total,
                'notes' => $this->notes,
                'created_at' => $this->created_at?->toISOString(),
                'confirmed_at' => $this->confirmed_at?->toISOString(),
            ],
            'relationships' => [
                'customer' => new CustomerRelationship($this->whenLoaded('customer')),
                'items' => OrderItemRelationship::collection($this->whenLoaded('items')),
            ],
            'links' => [
                'self' => route('api.orders.show', $this),
            ],
        ];
    }
}

class OrderCollection extends JsonResource
{
    public function toArray($request): array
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

### Controller
```php
// app/Http/Controllers/Api/OrderController.php
class OrderController extends Controller
{
    public function index(Request $request): OrderCollection
    {
        $query = Order::query()->with(['customer', 'items.product']);
        
        // Filters
        if ($request->has('status')) {
            $query->whereIn('status', explode(',', $request->status));
        }
        if ($request->has('customer_id')) {
            $query->where('customer_id', $request->customer_id);
        }
        
        // Sorting
        $sort = $request->get('sort', '-created_at');
        foreach (explode(',', $sort) as $field) {
            $direction = Str::startsWith($field, '-') ? 'desc' : 'asc';
            $field = ltrim($field, '-');
            $query->orderBy($field, $direction);
        }
        
        // Pagination
        $perPage = min($request->integer('per_page', 25), 100);
        $orders = $query->paginate($perPage);
        
        // Sparse fieldsets
        if ($fields = $request->get('fields')) {
            $orders->getCollection()->transform(fn ($o) => $o->setVisibleFields(explode(',', $fields)));
        }
        
        return new OrderCollection($orders);
    }

    public function store(CreateOrderRequest $request): JsonResponse
    {
        $order = $this->orderService->create($request->toDTO());
        
        return (new OrderResource($order->load(['customer', 'items.product'])))
            ->response()
            ->setStatusCode(201);
    }

    public function show(Order $order): OrderResource
    {
        return new OrderResource($order->load(['customer', 'items.product']));
    }

    public function update(UpdateOrderRequest $request, Order $order): OrderResource
    {
        $order = $this->orderService->update($order, $request->toDTO());
        return new OrderResource($order->load(['customer', 'items.product']));
    }

    public function destroy(Order $order): JsonResponse
    {
        $this->orderService->cancel($order, $request->string('reason'));
        return response()->json(null, 204);
    }
}
```

### Exception Handler
```php
// app/Exceptions/Handler.php
public function render($request, Throwable $exception): JsonResponse
{
    if ($request->expectsJson()) {
        return match (true) {
            $exception instanceof ValidationException => $this->renderValidation($exception),
            $exception instanceof ModelNotFoundException => $this->renderNotFound($exception),
            $exception instanceof InsufficientStockException => $this->renderConflict($exception),
            $exception instanceof AuthorizationException => $this->renderForbidden($exception),
            $exception instanceof AuthenticationException => $this->renderUnauthenticated($exception),
            default => $this->renderServerError($exception),
        };
    }
    return parent::render($request, $exception);
}

private function renderValidation(ValidationException $e): JsonResponse
{
    $errors = collect($e->errors())->flatMap(function ($messages, $field) {
        return collect($messages)->map(fn ($msg) => [
            'status' => '422',
            'code' => 'VALIDATION_ERROR',
            'title' => 'Validation failed',
            'detail' => $msg,
            'source' => ['pointer' => "/data/attributes/$field"],
        ]);
    })->values()->all();

    return response()->json(['errors' => $errors], 422);
}
```

## Testing

### Contract Tests
```php
// tests/Api/OrdersTest.php
it('returns paginated orders with correct structure', function () {
    Order::factory()->count(30)->create();
    
    $response = $this->getJson('/api/v1/orders?page=1&per_page=10');
    
    $response->assertOk()
        ->assertJsonStructure([
            'data' => [
                '*' => ['id', 'type', 'attributes', 'relationships', 'links']
            ],
            'meta' => ['total', 'per_page', 'current_page', 'last_page'],
            'links' => ['first', 'last', 'prev', 'next'],
        ]);
});

it('creates order and returns 201 with location header', function () {
    $customer = Customer::factory()->create();
    $product = Product::factory()->create(['stock' => 10]);
    
    $response = $this->postJson('/api/v1/orders', [
        'data' => [
            'type' => 'order',
            'attributes' => ['customer_id' => $customer->id],
            'relationships' => [
                'items' => [
                    'data' => [['type' => 'order_item', 'attributes' => ['product_id' => $product->id, 'quantity' => 2]]]
                ]
            ]
        ]
    ]);
    
    $response->assertCreated()
        ->assertHeader('Location', fn ($url) => Str::contains($url, '/api/v1/orders/'))
        ->assertJsonPath('data.attributes.status', 'pending');
});
```