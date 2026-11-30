---
name: api-security
description: API security best practices - authentication, authorization, rate limiting, input validation, encryption, and threat prevention
---

# API Security Skill

## Purpose
Comprehensive security guidelines for protecting REST/GraphQL APIs against OWASP API Top 10 and common vulnerabilities.

## OWASP API Top 10 (2023)

| ID | Risk | Mitigation |
|----|------|------------|
| **API1** | Broken Object Level Authorization | Implement proper authorization checks per object |
| **API2** | Broken Authentication | Strong auth, MFA, token rotation, secure password reset |
| **API3** | Broken Object Property Level Authorization | Field-level permissions, DTOs, sparse fieldsets |
| **API4** | Unrestricted Resource Consumption | Rate limiting, pagination limits, query complexity limits |
| **API5** | Broken Function Level Authorization | RBAC/ABAC, explicit deny-by-default |
| **API6** | Unrestricted Access to Sensitive Business Flows | Business logic validation, fraud detection |
| **API7** | Server-Side Request Forgery (SSRF) | URL validation, allowlists, network segmentation |
| **API8** | Security Misconfiguration | Secure defaults, automated scans, hardening |
| **API9** | Improper Inventory Management | API catalog, versioning, deprecation policy |
| **API10** | Unsafe Consumption of APIs | Validate/sanitize third-party responses |

## Authentication

### JWT Best Practices
```php
// Token structure (RS256 asymmetric)
{
  "iss": "https://api.pabili.com",
  "sub": "user_123",
  "aud": "pabili-api",
  "iat": 1705312800,
  "exp": 1705316400,  // 1 hour max
  "jti": "unique-token-id",
  "scope": "orders:read orders:write customers:read",
  "permissions": ["orders:create", "orders:cancel"],
  "branch_id": 5
}

// ✅ Good practices
- Use RS256 (not HS256) — public/private key pair
- Short expiry (15-60 min) + refresh tokens
- Include `jti` for revocation
- Validate `iss`, `aud`, `exp`, `nbf`
- Store refresh tokens hashed in DB
- Rotate keys periodically (JWKS endpoint)

// ❌ Bad practices
- Long-lived tokens (no expiry)
- Symmetric keys (HS256) in distributed systems
- Sensitive data in payload (passwords, PII)
- No token revocation mechanism
```

### Token Revocation
```php
// Redis-based blocklist (fast lookup)
class TokenRevocationService
{
    public function revoke(string $jti, int $ttl): void
    {
        // TTL = token remaining lifetime
        Redis::setex("revoked_token:{$jti}", $ttl, '1');
    }

    public function isRevoked(string $jti): bool
    {
        return Redis::exists("revoked_token:{$jti}");
    }
}

// Middleware
public function handle($request, Closure $next)
{
    $token = $request->bearerToken();
    $payload = JWT::decode($token, ...);
    
    if ($this->revocation->isRevoked($payload->jti)) {
        throw new AuthenticationException('Token revoked');
    }
    
    return $next($request);
}
```

### Refresh Token Rotation
```php
class AuthService
{
    public function login(Credentials $credentials): TokenPair
    {
        $user = $this->verifyCredentials($credentials);
        
        $accessToken = $this->jwt->issue($user, expiresIn: 15 * 60);
        $refreshToken = $this->generateRefreshToken($user);
        
        // Store hash, not plain token
        $this->refreshTokenRepo->save(
            userId: $user->id,
            tokenHash: hash('sha256', $refreshToken),
            expiresAt: now()->addDays(30),
            deviceInfo: $request->header('User-Agent'),
        );
        
        return new TokenPair($accessToken, $refreshToken);
    }

    public function refresh(string $refreshToken): TokenPair
    {
        $hash = hash('sha256', $refreshToken);
        $stored = $this->refreshTokenRepo->findByHash($hash);
        
        if (!$stored || $stored->isExpired() || $stored->isRevoked()) {
            throw new AuthenticationException('Invalid refresh token');
        }
        
        // ROTATE: Revoke old, issue new
        $this->refreshTokenRepo->revoke($stored->id);
        
        return $this->login(new Credentials($stored->user_id)); // Re-issue pair
    }
}
```

## Authorization

### RBAC + ABAC Hybrid
```php
// Permissions (stored in DB, cached in Redis)
enum Permission: string
{
    case ORDERS_VIEW = 'orders:view';
    case ORDERS_CREATE = 'orders:create';
    case ORDERS_CANCEL = 'orders:cancel';
    case ORDERS_REFUND = 'orders:refund';
    case CUSTOMERS_VIEW = 'customers:view';
    case CUSTOMERS_MANAGE = 'customers:manage';
    case REPORTS_VIEW = 'reports:view';
    case ADMIN_ACCESS = 'admin:access';
}

// Roles
enum Role: string
{
    case CASHIER = 'cashier';
    case MANAGER = 'manager';
    case ADMIN = 'admin';
    case OWNER = 'owner';
}

// Role → Permissions mapping
const ROLE_PERMISSIONS = [
    Role::CASHIER => [
        Permission::ORDERS_VIEW,
        Permission::ORDERS_CREATE,
        Permission::CUSTOMERS_VIEW,
    ],
    Role::MANAGER => [
        Permission::ORDERS_VIEW,
        Permission::ORDERS_CREATE,
        Permission::ORDERS_CANCEL,
        Permission::ORDERS_REFUND,
        Permission::CUSTOMERS_VIEW,
        Permission::CUSTOMERS_MANAGE,
        Permission::REPORTS_VIEW,
    ],
    Role::ADMIN => array_values(Permission::cases()),
    Role::OWNER => array_values(Permission::cases()),
];

// Policy (Laravel)
class OrderPolicy
{
    public function view(User $user, Order $order): bool
    {
        return $user->hasPermission(Permission::ORDERS_VIEW)
            && $this->checkScope($user, $order);
    }

    public function cancel(User $user, Order $order): bool
    {
        if (!$user->hasPermission(Permission::ORDERS_CANCEL)) return false;
        if (!$order->status->canTransitionTo(OrderStatus::CANCELLED)) return false;
        
        return $this->checkScope($user, $order);
    }

    private function checkScope(User $user, Order $order): bool
    {
        // Branch isolation (multi-tenancy)
        if ($user->branch_id && $order->branch_id !== $user->branch_id) {
            return false;
        }
        
        // Ownership (cashiers only see own orders)
        if ($user->role === Role::CASHIER && $order->user_id !== $user->id) {
            return false;
        }
        
        return true;
    }
}
```

### Field-Level Authorization (API3)
```php
// Resource with conditional fields
class OrderResource extends JsonResource
{
    public function toArray($request): array
    {
        $user = $request->user();
        
        return [
            'id' => $this->id,
            'order_number' => $this->order_number,
            'status' => $this->status,
            'total_amount' => $this->total_amount,
            
            // Only managers+ see profit margins
            'cost_amount' => $user->hasPermission(Permission::REPORTS_VIEW) 
                ? $this->cost_amount 
                : null,
            
            // Only admins see internal notes
            'internal_notes' => $user->hasPermission(Permission::ADMIN_ACCESS)
                ? $this->internal_notes
                : null,
                
            // Customer sees only their own payment info
            'payment_method' => $this->when(
                $user->id === $this->customer_id || $user->hasPermission(Permission::ORDERS_VIEW),
                $this->payment_method
            ),
        ];
    }
}
```

## Rate Limiting & Throttling

### Multi-Tier Limits
```php
// config/rate-limit.php
return [
    'tiers' => [
        'anonymous' => [
            'requests' => 30,
            'window' => '1m',
            'burst' => 5,
        ],
        'authenticated' => [
            'requests' => 300,
            'window' => '1m',
            'burst' => 50,
        ],
        'premium' => [
            'requests' => 1000,
            'window' => '1m',
            'burst' => 200,
        ],
        'internal' => [
            'requests' => 10000,
            'window' => '1m',
            'burst' => 2000,
        ],
    ],
    
    'endpoints' => [
        'auth:login' => ['requests' => 5, 'window' => '1m'],
        'auth:register' => ['requests' => 3, 'window' => '1h'],
        'auth:password-reset' => ['requests' => 2, 'window' => '1h'],
        'orders:create' => ['requests' => 30, 'window' => '1m'],
        'webhooks:*' => ['requests' => 100, 'window' => '1m'],
    ],
];
```

### Implementation (Laravel)
```php
// app/Http/Middleware/RateLimitMiddleware.php
class RateLimitMiddleware
{
    public function handle($request, Closure $next)
    {
        $key = $this->resolveKey($request);
        $tier = $this->resolveTier($request);
        $limit = config("rate-limit.tiers.{$tier}");
        
        // Check endpoint-specific override
        $endpointLimit = config("rate-limit.endpoints.{$this->getEndpointName($request)}");
        if ($endpointLimit) $limit = $endpointLimit;
        
        $limiter = app(RateLimiter::class);
        
        if ($limiter->tooManyAttempts($key, $limit['requests'])) {
            $retryAfter = $limiter->availableIn($key);
            
            return response()->json([
                'errors' => [[
                    'status' => '429',
                    'code' => 'RATE_LIMITED',
                    'title' => 'Too many requests',
                    'detail' => "Rate limit exceeded. Try again in {$retryAfter} seconds.",
                    'meta' => ['retry_after' => $retryAfter],
                ]]
            ], 429)->header('Retry-After', $retryAfter)
              ->header('X-RateLimit-Limit', $limit['requests'])
              ->header('X-RateLimit-Remaining', 0)
              ->header('X-RateLimit-Reset', now()->addSeconds($retryAfter)->timestamp);
        }
        
        $limiter->hit($key, $limit['window']);
        
        $response = $next($request);
        
        return $response->header('X-RateLimit-Limit', $limit['requests'])
            ->header('X-RateLimit-Remaining', $limiter->retriesLeft($key, $limit['requests']))
            ->header('X-RateLimit-Reset', now()->addSeconds($limiter->availableIn($key))->timestamp);
    }
    
    private function resolveKey(Request $request): string
    {
        // User-based for authenticated, IP-based for anonymous
        return $request->user() 
            ? "user:{$request->user()->id}" 
            : "ip:{$request->ip()}";
    }
    
    private function resolveTier(Request $request): string
    {
        if (!$request->user()) return 'anonymous';
        if ($request->user()->isInternal()) return 'internal';
        return $request->user()->subscription_tier ?? 'authenticated';
    }
}
```

## Input Validation & Sanitization

### Strict Validation
```php
// app/Http/Requests/CreateOrderRequest.php
class CreateOrderRequest extends FormRequest
{
    public function rules(): array
    {
        return [
            'customer_id' => ['required', 'uuid', 'exists:customers,id'],
            'currency' => ['required', 'string', 'size:3', 'in:PHP,USD'],
            'notes' => ['nullable', 'string', 'max:1000', new NoXSS],
            'items' => ['required', 'array', 'min:1', 'max:50'],
            'items.*.product_id' => ['required', 'uuid', 'exists:products,id'],
            'items.*.quantity' => ['required', 'integer', 'min:1', 'max:999'],
            'items.*.unit_price' => ['sometimes', 'integer', 'min:0', 'max:100000000'],
            'shipping_address' => ['sometimes', 'array'],
            'shipping_address.street' => ['required_with:shipping_address', 'string', 'max:255'],
            'shipping_address.city' => ['required_with:shipping_address', 'string', 'max:100'],
            'shipping_address.postal_code' => ['required_with:shipping_address', 'string', 'max:20'],
        ];
    }
    
    public function bodyParameters(): array
    {
        return [
            'customer_id' => ['description' => 'Customer UUID', 'example' => 'cus_abc123'],
            'items' => ['description' => 'Order items', 'example' => [['product_id' => 'prod_123', 'quantity' => 2]]],
        ];
    }
}

// Custom rule: NoXSS
class NoXSS implements ValidationRule
{
    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (is_string($value) && preg_match('/<script|on\w+\s*=|javascript:/i', $value)) {
            $fail('The :attribute contains potentially dangerous content.');
        }
    }
}
```

### Mass Assignment Protection
```php
// Model
class Order extends Model
{
    protected $fillable = [
        'customer_id', 'currency', 'notes', 'shipping_address',
        'billing_address', 'status', // NOT: user_id, branch_id, totals
    ];
    
    // Or use guarded
    protected $guarded = ['id', 'user_id', 'branch_id', 'subtotal', 'total_amount'];
}

// Service (explicit assignment)
public function create(CreateOrderDTO $dto): Order
{
    return Order::create([
        'customer_id' => $dto->customerId,
        'currency' => $dto->currency,
        'notes' => $dto->notes,
        'user_id' => auth()->id(),        // Set explicitly
        'branch_id' => auth()->user()->branch_id, // Set explicitly
    ]);
}
```

## Encryption & Data Protection

### At Rest (Database)
```php
// Encrypted casts for sensitive fields
class Customer extends Model
{
    protected $casts = [
        'tax_id' => 'encrypted',
        'bank_account' => 'encrypted:array',
        'api_credentials' => 'encrypted:collection',
    ];
}

// Migration
$table->text('tax_id')->nullable(); // Encrypted automatically
$table->json('bank_account')->nullable();
```

### In Transit
```php
// Enforce HTTPS
// .htaccess / nginx
# Force HTTPS
if ($scheme = 'http') {
    return 301 https://$host$request_uri;
}

# HSTS
add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;

# Security headers
add_header X-Content-Type-Options "nosniff" always;
add_header X-Frame-Options "DENY" always;
add_header X-XSS-Protection "1; mode=block" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Content-Security-Policy "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self'; connect-src 'self' https://api.pabili.com;" always;
```

### API Key Management
```php
class ApiKeyService
{
    public function generate(string $name, array $permissions, ?Carbon $expiresAt = null): ApiKey
    {
        $plainKey = 'pk_' . Str::random(48); // pk_live_..., pk_test_...
        $hash = hash('sha256', $plainKey);
        $prefix = substr($plainKey, 0, 12); // For identification
        
        $apiKey = ApiKey::create([
            'name' => $name,
            'key_hash' => $hash,
            'key_prefix' => $prefix,
            'permissions' => $permissions,
            'expires_at' => $expiresAt,
            'last_used_at' => null,
        ]);
        
        // Return plain key ONLY once
        $apiKey->plain_key = $plainKey;
        return $apiKey;
    }
    
    public function validate(string $providedKey): ?ApiKey
    {
        $prefix = substr($providedKey, 0, 12);
        $apiKey = ApiKey::where('key_prefix', $prefix)->first();
        
        if (!$apiKey || $apiKey->isExpired() || $apiKey->revoked) {
            return null;
        }
        
        if (!hash_equals($apiKey->key_hash, hash('sha256', $providedKey))) {
            return null;
        }
        
        $apiKey->update(['last_used_at' => now()]);
        return $apiKey;
    }
}
```

## SSRF Protection (API7)

### URL Validation
```php
class SafeHttpClient
{
    private const ALLOWED_SCHEMES = ['https'];
    private const BLOCKED_HOSTS = [
        'localhost', '127.0.0.1', '::1', '0.0.0.0',
        '169.254.169.254', // AWS metadata
        'metadata.google.internal', // GCP metadata
    ];
    private const BLOCKED_CIDRS = [
        '10.0.0.0/8',
        '172.16.0.0/12',
        '192.168.0.0/16',
        '127.0.0.0/8',
        '169.254.0.0/16',
        '::1/128',
        'fc00::/7',
    ];
    
    public function get(string $url, array $options = []): Response
    {
        $this->validateUrl($url);
        return $this->client->get($url, $options);
    }
    
    private function validateUrl(string $url): void
    {
        $parsed = parse_url($url);
        
        if (!$parsed || !in_array($parsed['scheme'], self::ALLOWED_SCHEMES)) {
            throw new \InvalidArgumentException('Only HTTPS URLs allowed');
        }
        
        $host = $parsed['host'] ?? '';
        if (in_array($host, self::BLOCKED_HOSTS)) {
            throw new \InvalidArgumentException('Access to localhost/metadata endpoints blocked');
        }
        
        // Resolve DNS and check IP
        $ips = dns_get_record($host, DNS_A | DNS_AAAA);
        foreach ($ips as $record) {
            $ip = $record['ip'] ?? $record['ipv6'] ?? null;
            if ($ip && $this->isPrivateIp($ip)) {
                throw new \InvalidArgumentException('Access to private IP ranges blocked');
            }
        }
    }
    
    private function isPrivateIp(string $ip): bool
    {
        foreach (self::BLOCKED_CIDRS as $cidr) {
            if ($this->ipInCidr($ip, $cidr)) return true;
        }
        return false;
    }
}
```

## Security Headers & CORS

### CORS Configuration
```php
// config/cors.php
return [
    'paths' => ['api/*', 'webhooks/*'],
    'allowed_methods' => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    'allowed_origins' => [
        'https://app.pabili.com',
        'https://admin.pabili.com',
        'https://pos.pabili.com',
        // No wildcards in production!
    ],
    'allowed_origins_patterns' => [
        'https://*.pabili.com', // Subdomains only
    ],
    'allowed_headers' => [
        'Content-Type', 
        'Authorization', 
        'X-API-Key',
        'X-Requested-With',
        'Accept',
        'Origin',
    ],
    'exposed_headers' => [
        'X-RateLimit-Limit',
        'X-RateLimit-Remaining',
        'X-RateLimit-Reset',
        'Retry-After',
    ],
    'max_age' => 3600,
    'supports_credentials' => false, // No cookies for API
];
```

### Content Security Policy for API
```php
// Middleware
public function handle($request, Closure $next)
{
    $response = $next($request);
    
    // API responses shouldn't be embedded
    $response->headers->set('Content-Security-Policy', "default-src 'none'; frame-ancestors 'none';");
    $response->headers->set('X-Content-Type-Options', 'nosniff');
    $response->headers->set('X-Frame-Options', 'DENY');
    $response->headers->set('Cross-Origin-Resource-Policy', 'same-origin');
    $response->headers->set('Cross-Origin-Opener-Policy', 'same-origin');
    
    return $response;
}
```

## Audit Logging

### Security Events
```php
// Events to log (immutable, append-only)
enum SecurityEventType: string
{
    case LOGIN_SUCCESS = 'auth.login.success';
    case LOGIN_FAILED = 'auth.login.failed';
    case LOGOUT = 'auth.logout';
    case PASSWORD_CHANGED = 'auth.password.changed';
    case MFA_ENABLED = 'auth.mfa.enabled';
    case MFA_DISABLED = 'auth.mfa.disabled';
    case TOKEN_REVOKED = 'auth.token.revoked';
    case PERMISSION_DENIED = 'authz.permission.denied';
    case RATE_LIMITED = 'security.rate_limited';
    case SUSPICIOUS_ACTIVITY = 'security.suspicious';
    case DATA_EXPORT = 'data.export';
    case DATA_ACCESS = 'data.access';
    case CONFIG_CHANGED = 'config.changed';
}

class SecurityAuditLogger
{
    public function log(SecurityEventType $type, array $context): void
    {
        $entry = [
            'event' => $type->value,
            'timestamp' => now()->toISOString(),
            'ip' => request()->ip(),
            'user_agent' => request()->userAgent(),
            'user_id' => auth()->id(),
            'request_id' => request()->header('X-Request-ID'),
            'context' => $context,
        ];
        
        // Write to secure log (separate from app logs)
        Log::channel('security')->info(json_encode($entry));
        
        // Alert on critical events
        if (in_array($type, [
            SecurityEventType::LOGIN_FAILED,
            SecurityEventType::PERMISSION_DENIED,
            SecurityEventType::SUSPICIOUS_ACTIVITY,
        ])) {
            $this->alertSecurityTeam($entry);
        }
    }
}
```

## Vulnerability Scanning

### Automated Checks
```yaml
# .github/workflows/security.yml
name: Security Scan
on: [push, pull_request, schedule]
jobs:
  sast:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Run PHPStan
        run: composer run phpstan
      - name: Run Psalm
        run: composer run psalm
      - name: Run Laravel Security Check
        run: composer run security:check
      
  dast:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Start API
        run: docker-compose up -d api
      - name: Run OWASP ZAP
        uses: zaproxy/action-full-scan@v0.7.0
        with:
          target: 'http://localhost:8000'
          rules: 'Strict'
          
  dependency:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Check dependencies
        run: composer audit --format=json
      - name: Run Snyk
        uses: snyk/actions/composer@master
```

## Testing Security

```php
// tests/Security/ApiSecurityTest.php
it('blocks access to other branch orders', function () {
    $userA = User::factory()->create(['branch_id' => 1]);
    $userB = User::factory()->create(['branch_id' => 2]);
    $order = Order::factory()->create(['branch_id' => 1, 'user_id' => $userA->id]);
    
    $response = $this->actingAs($userB)->getJson("/api/v1/orders/{$order->id}");
    
    $response->assertForbidden();
});

it('prevents mass assignment of protected fields', function () {
    $user = User::factory()->create();
    $order = Order::factory()->create(['total_amount' => 10000]);
    
    $response = $this->actingAs($user)->patchJson("/api/v1/orders/{$order->id}", [
        'data' => [
            'type' => 'order',
            'id' => $order->id,
            'attributes' => [
                'total_amount' => 1, // Try to change price
                'status' => 'delivered', // Try to change status
            ]
        ]
    ]);
    
    $response->assertOk();
    $this->assertDatabaseHas('orders', ['id' => $order->id, 'total_amount' => 10000]);
});

it('rate limits login endpoint', function () {
    for ($i = 0; $i < 6; $i++) {
        $this->postJson('/api/v1/auth/login', ['email' => 'test@test.com', 'password' => 'wrong']);
    }
    
    $response = $this->postJson('/api/v1/auth/login', ['email' => 'test@test.com', 'password' => 'wrong']);
    $response->assertStatus(429);
});

it('validates JWT signature and expiry', function () {
    $expiredToken = JWT::encode(['exp' => time() - 3600], 'secret', 'HS256');
    $tamperedToken = JWT::encode(['exp' => time() + 3600, 'sub' => 999], 'wrong-secret', 'HS256');
    
    $this->withHeaders(['Authorization' => "Bearer {$expiredToken}"])
        ->getJson('/api/v1/orders')
        ->assertUnauthorized();
        
    $this->withHeaders(['Authorization' => "Bearer {$tamperedToken}"])
        ->getJson('/api/v1/orders')
        ->assertUnauthorized();
});
```