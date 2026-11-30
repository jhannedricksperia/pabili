---
name: authentication-authorization
description: Authentication and authorization patterns - JWT, OAuth2, RBAC, ABAC, session management, MFA, and token security
---

# Authentication & Authorization Skill

## Purpose
Complete authentication and authorization implementation - JWT tokens, OAuth2/OIDC, RBAC/ABAC, session management, MFA, and secure token handling.

## JWT Token Management

### Token Structure & Signing
```php
// auth/JwtTokenManager.php
namespace App\Auth;

use Firebase\JWT\JWT;
use Firebase\JWT\Key;
use Firebase\JWT\ExpiredException;
use Firebase\JWT\SignatureInvalidException;

class JwtTokenManager
{
    private string $privateKey;
    private string $publicKey;
    private string $algorithm = 'RS256';
    private int $accessTtl = 900;      // 15 minutes
    private int $refreshTtl = 604800;  // 7 days
    private string $issuer = 'pabili-pos';
    private string $audience = 'pabili-api';

    public function __construct()
    {
        $this->privateKey = file_get_contents(config('jwt.private_key_path'));
        $this->publicKey = file_get_contents(config('jwt.public_key_path'));
    }

    public function createAccessToken(User $user, array $claims = []): string
    {
        $now = time();
        $payload = array_merge([
            'iss' => $this->issuer,
            'aud' => $this->audience,
            'iat' => $now,
            'nbf' => $now,
            'exp' => $now + $this->accessTtl,
            'sub' => (string) $user->id,
            'jti' => bin2hex(random_bytes(16)),
            'type' => 'access',
            'roles' => $user->roles->pluck('name')->toArray(),
            'permissions' => $user->getAllPermissions()->pluck('name')->toArray(),
        ], $claims);

        return JWT::encode($payload, $this->privateKey, $this->algorithm);
    }

    public function createRefreshToken(User $user, string $deviceId): string
    {
        $now = time();
        $payload = [
            'iss' => $this->issuer,
            'aud' => $this->audience,
            'iat' => $now,
            'nbf' => $now,
            'exp' => $now + $this->refreshTtl,
            'sub' => (string) $user->id,
            'jti' => bin2hex(random_bytes(16)),
            'type' => 'refresh',
            'device_id' => $deviceId,
        ];

        return JWT::encode($payload, $this->privateKey, $this->algorithm);
    }

    public function validateAccessToken(string $token): array
    {
        try {
            $decoded = JWT::decode($token, new Key($this->publicKey, $this->algorithm));
            
            // Validate claims
            $this->validateClaims($decoded, 'access');
            
            return (array) $decoded;
        } catch (ExpiredException $e) {
            throw new TokenExpiredException('Access token expired');
        } catch (SignatureInvalidException $e) {
            throw new InvalidTokenException('Invalid token signature');
        } catch (\Exception $e) {
            throw new InvalidTokenException('Invalid token: ' . $e->getMessage());
        }
    }

    public function validateRefreshToken(string $token): array
    {
        try {
            $decoded = JWT::decode($token, new Key($this->publicKey, $this->algorithm));
            $this->validateClaims($decoded, 'refresh');
            return (array) $decoded;
        } catch (ExpiredException $e) {
            throw new TokenExpiredException('Refresh token expired');
        } catch (\Exception $e) {
            throw new InvalidTokenException('Invalid refresh token');
        }
    }

    private function validateClaims(object $decoded, string $expectedType): void
    {
        if ($decoded->iss !== $this->issuer) {
            throw new InvalidTokenException('Invalid issuer');
        }
        if ($decoded->aud !== $this->audience) {
            throw new InvalidTokenException('Invalid audience');
        }
        if ($decoded->type !== $expectedType) {
            throw new InvalidTokenException('Invalid token type');
        }
    }

    public function getAccessTtl(): int { return $this->accessTtl; }
    public function getRefreshTtl(): int { return $this->refreshTtl; }
}
```

### Token Blacklisting (Logout)
```php
// auth/TokenBlacklist.php
namespace App\Auth;

use Illuminate\Support\Facades\Redis;

class TokenBlacklist
{
    private const PREFIX = 'token_blacklist:';

    public function blacklist(string $jti, int $ttl): void
    {
        Redis::setex(self::PREFIX . $jti, $ttl, '1');
    }

    public function isBlacklisted(string $jti): bool
    {
        return Redis::exists(self::PREFIX . $jti);
    }

    public function blacklistUserTokens(int $userId): void
    {
        // Pattern-based deletion requires SCAN
        $pattern = self::PREFIX . 'user:' . $userId . ':*';
        $keys = Redis::keys($pattern);
        if ($keys) Redis::del($keys);
    }
}

// Middleware to check blacklist
class CheckTokenBlacklist
{
    public function handle($request, Closure $next)
    {
        $token = $request->bearerToken();
        if ($token) {
            $jwt = new JwtTokenManager();
            $payload = $jwt->validateAccessToken($token);
            
            if (app(TokenBlacklist::class)->isBlacklisted($payload['jti'])) {
                return response()->json(['error' => 'Token revoked'], 401);
            }
        }
        return $next($request);
    }
}
```

## OAuth2 / OIDC Integration

### Authorization Server (Laravel Passport)
```php
// AuthServiceProvider.php
Passport::tokensCan([
    'pos:read' => 'Read POS data',
    'pos:write' => 'Write POS data',
    'admin:read' => 'Read admin data',
    'admin:write' => 'Write admin data',
]);

Passport::setDefaultScope(['pos:read', 'pos:write']);

// Personal access tokens for devices
Passport::enablePasswordGrant(); // For trusted first-party clients only
```

### Resource Server (Token Validation)
```php
// Middleware for scope checking
class CheckScope
{
    public function handle($request, Closure $next, ...$scopes)
    {
        $token = $request->user()?->tokenCan($scopes);
        
        if (!$token) {
            return response()->json([
                'error' => 'insufficient_scope',
                'message' => 'Required scope: ' . implode(' ', $scopes),
            ], 403);
        }
        
        return $next($request);
    }
}

// Route usage
Route::middleware('auth:api', 'scope:pos:write')->group(function () {
    Route::post('/sales', [SaleController::class, 'store']);
    Route::post('/inventory/adjust', [InventoryController::class, 'adjust']);
});
```

### OIDC Client (Frontend Integration)
```typescript
// auth/oidc-client.ts
import { UserManager, WebStorageStateStore, User } from 'oidc-client-ts';

const oidcConfig = {
    authority: 'https://auth.pabili.com',
    client_id: 'pos-client',
    redirect_uri: 'https://pos.pabili.com/callback',
    post_logout_redirect_uri: 'https://pos.pabili.com/logout',
    response_type: 'code',
    scope: 'openid profile email pos:read pos:write offline_access',
    automaticSilentRenew: true,
    silent_redirect_uri: 'https://pos.pabili.com/silent-renew.html',
    userStore: new WebStorageStateStore({ store: window.localStorage }),
};

export const userManager = new UserManager(oidcConfig);

export async function getAccessToken(): Promise<string> {
    const user = await userManager.getUser();
    if (!user || user.expired) {
        const newUser = await userManager.signinSilent();
        return newUser.access_token;
    }
    return user.access_token;
}

export function login(): Promise<void> {
    return userManager.signinRedirect();
}

export function logout(): Promise<void> {
    return userManager.signoutRedirect();
}
```

## RBAC (Role-Based Access Control)

### Roles & Permissions
```php
// Models
class Role extends Model
{
    public function permissions(): BelongsToMany
    {
        return $this->belongsToMany(Permission::class);
    }
    
    public function users(): BelongsToMany
    {
        return $this->belongsToMany(User::class);
    }
}

class Permission extends Model
{
    protected $fillable = ['name', 'guard_name', 'description', 'group'];
    
    // Groups: pos, inventory, customers, reports, admin, settings
}

// Default roles for POS
Role::create(['name' => 'super_admin', 'guard_name' => 'api']);
Role::create(['name' => 'store_manager', 'guard_name' => 'api']);
Role::create(['name' => 'cashier', 'guard_name' => 'api']);
Role::create(['name' => 'inventory_clerk', 'guard_name' => 'api']);
Role::create(['name' => 'viewer', 'guard_name' => 'api']);

// Permissions by group
$posPermissions = [
    'pos.sales.create', 'pos.sales.view', 'pos.sales.refund', 'pos.sales.void',
    'pos.payments.process', 'pos.payments.view', 'pos.discounts.apply',
];
$inventoryPermissions = [
    'inventory.view', 'inventory.adjust', 'inventory.transfer', 'inventory.count',
    'inventory.reorder', 'inventory.valuation',
];
$reportPermissions = [
    'reports.sales.view', 'reports.inventory.view', 'reports.financial.view',
    'reports.analytics.view', 'reports.export',
];
$adminPermissions = [
    'users.manage', 'roles.manage', 'stores.manage', 'settings.manage',
    'audit.view', 'backup.manage',
];

// Assign permissions to roles
$superAdmin->givePermissionTo(array_merge(...$posPermissions, ...$inventoryPermissions, ...$reportPermissions, ...$adminPermissions));
$storeManager->givePermissionTo(array_merge(...$posPermissions, ...$inventoryPermissions, ...$reportPermissions));
$cashier->givePermissionTo(['pos.sales.create', 'pos.sales.view', 'pos.payments.process', 'pos.discounts.apply']);
$inventoryClerk->givePermissionTo($inventoryPermissions);
$viewer->givePermissionTo(['pos.sales.view', 'inventory.view', 'reports.sales.view']);
```

### Policy-Based Authorization
```php
// Policies
class SalePolicy
{
    public function viewAny(User $user): bool
    {
        return $user->can('pos.sales.view');
    }
    
    public function view(User $user, Sale $sale): bool
    {
        if ($user->can('pos.sales.view')) return true;
        // Store manager sees only their store's sales
        return $user->store_id === $sale->store_id;
    }
    
    public function create(User $user): bool
    {
        return $user->can('pos.sales.create');
    }
    
    public function refund(User $user, Sale $sale): bool
    {
        if (!$user->can('pos.sales.refund')) return false;
        // Only same day, under limit
        return $sale->created_at->isToday() && $sale->total < 50000; // ₱500
    }
    
    public function void(User $user, Sale $sale): bool
    {
        return $user->can('pos.sales.void') && $sale->status === 'pending';
    }
}

// Register in AuthServiceProvider
protected $policies = [
    Sale::class => SalePolicy::class,
    Product::class => ProductPolicy::class,
    Inventory::class => InventoryPolicy::class,
];

// Usage in controllers
public function refund(Request $request, Sale $sale)
{
    $this->authorize('refund', $sale);
    // ...
}
```

## ABAC (Attribute-Based Access Control)

### Dynamic Policy Engine
```php
// auth/AbacEngine.php
namespace App\Auth;

class AbacEngine
{
    public function evaluate(RequestContext $context, Policy $policy): Decision
    {
        foreach ($policy->rules as $rule) {
            $result = $this->evaluateRule($rule, $context);
            if ($result === Decision::DENY) return Decision::DENY;
            if ($result === Decision::PERMIT) return Decision::PERMIT;
        }
        return Decision::NOT_APPLICABLE;
    }
    
    private function evaluateRule(Rule $rule, RequestContext $context): Decision
    {
        // Subject attributes
        if (!empty($rule->subject)) {
            if (!$this->matchAttributes($rule->subject, $context->subject->attributes)) {
                return Decision::NOT_APPLICABLE;
            }
        }
        
        // Resource attributes
        if (!empty($rule->resource)) {
            if (!$this->matchAttributes($rule->resource, $context->resource->attributes)) {
                return Decision::NOT_APPLICABLE;
            }
        }
        
        // Environment attributes (time, location, etc.)
        if (!empty($rule->environment)) {
            if (!$this->matchAttributes($rule->environment, $context->environment)) {
                return Decision::NOT_APPLICABLE;
            }
        }
        
        // Action match
        if (!in_array($context->action, $rule->actions)) {
            return Decision::NOT_APPLICABLE;
        }
        
        return $rule->effect; // PERMIT or DENY
    }
    
    private function matchAttributes(array $required, array $actual): bool
    {
        foreach ($required as $key => $value) {
            if (!isset($actual[$key])) return false;
            
            // Support operators: eq, ne, in, gt, lt, regex
            if (is_array($value) && isset($value['op'])) {
                if (!$this->compare($actual[$key], $value['op'], $value['value'])) {
                    return false;
                }
            } elseif ($actual[$key] !== $value) {
                return false;
            }
        }
        return true;
    }
}

// Example policy: Cashier can refund only own sales under ₱500 same day
$refundPolicy = new Policy([
    'rules' => [
        new Rule([
            'effect' => Decision::PERMIT,
            'actions' => ['refund'],
            'subject' => ['role' => 'cashier'],
            'resource' => [
                'cashier_id' => ['op' => 'eq', 'value' => '{subject.id}'],
                'total' => ['op' => 'lt', 'value' => 50000],
                'created_at' => ['op' => 'gt', 'value' => '{env.today_start}'],
            ],
        ]),
        new Rule([
            'effect' => Decision::PERMIT,
            'actions' => ['refund'],
            'subject' => ['role' => ['op' => 'in', 'value' => ['store_manager', 'super_admin']]],
        ]),
    ],
]);
```

## Multi-Factor Authentication (MFA)

### TOTP Implementation
```php
// auth/MfaService.php
namespace App\Auth;

use PragmaRX\Google2FA\Google2FA;

class MfaService
{
    private Google2FA $google2fa;
    private int $window = 1; // Allow 1 step before/after

    public function __construct()
    {
        $this->google2fa = new Google2FA();
    }

    public function generateSecret(): string
    {
        return $this->google2fa->generateSecretKey(32);
    }

    public function getQrCodeUrl(string $email, string $secret): string
    {
        return $this->google2fa->getQRCodeGoogleUrl(
            'Pabili POS',
            $email,
            $secret,
            200, 200
        );
    }

    public function verifyCode(string $secret, string $code): bool
    {
        return $this->google2fa->verifyKey($secret, $code, $this->window);
    }

    public function enableMfa(User $user, string $code): bool
    {
        if (!$this->verifyCode($user->mfa_secret, $code)) {
            return false;
        }
        
        $user->update([
            'mfa_enabled' => true,
            'mfa_recovery_codes' => $this->generateRecoveryCodes(10),
        ]);
        
        return true;
    }

    public function verifyMfa(User $user, string $code): bool
    {
        // Try TOTP
        if ($this->verifyCode($user->mfa_secret, $code)) {
            return true;
        }
        
        // Try recovery codes
        $codes = $user->mfa_recovery_codes ?? [];
        if (in_array($code, $codes)) {
            // Remove used recovery code
            $user->update([
                'mfa_recovery_codes' => array_diff($codes, [$code]),
            ]);
            return true;
        }
        
        return false;
    }

    private function generateRecoveryCodes(int $count): array
    {
        $codes = [];
        for ($i = 0; $i < $count; $i++) {
            $codes[] = strtoupper(substr(bin2hex(random_bytes(4)), 0, 8));
        }
        return $codes;
    }
}
```

### SMS/Email OTP (Backup)
```php
// auth/OtpService.php
class OtpService
{
    public function sendOtp(User $user, string $channel = 'sms'): string
    {
        $code = random_int(100000, 999999);
        $expiresAt = now()->addMinutes(5);
        
        OtpCode::create([
            'user_id' => $user->id,
            'code' => hash('sha256', (string)$code),
            'channel' => $channel,
            'expires_at' => $expiresAt,
        ]);
        
        if ($channel === 'sms') {
            Sms::send($user->phone, "Your Pabili POS code: $code");
        } else {
            Mail::to($user->email)->send(new OtpMail($code));
        }
        
        return (string)$code;
    }
    
    public function verifyOtp(User $user, string $code, string $channel = 'sms'): bool
    {
        $otp = OtpCode::where('user_id', $user->id)
            ->where('channel', $channel)
            ->where('expires_at', '>', now())
            ->first();
            
        if (!$otp) return false;
        
        if (hash_equals($otp->code, hash('sha256', $code))) {
            $otp->delete();
            return true;
        }
        
        return false;
    }
}
```

## Session Management

### Secure Session Config
```php
// config/session.php
return [
    'driver' => env('SESSION_DRIVER', 'redis'),
    'lifetime' => env('SESSION_LIFETIME', 120), // 2 hours
    'expire_on_close' => true,
    'encrypt' => true,
    'files' => storage_path('framework/sessions'),
    'connection' => 'session',
    'table' => 'sessions',
    'store' => 'default',
    'lottery' => [2, 100],
    'cookie' => env('SESSION_COOKIE', 'pabili_session'),
    'path' => '/',
    'domain' => env('SESSION_DOMAIN'),
    'secure' => env('SESSION_SECURE_COOKIE', true),
    'http_only' => true,
    'same_site' => 'lax',
    'partitioned' => true,
];

// Redis session config (config/database.php)
'redis' => [
    'client' => 'phpredis',
    'session' => [
        'url' => env('REDIS_SESSION_URL'),
        'prefix' => 'session:',
        'persistent' => true,
    ],
],
```

### Concurrent Session Control
```php
// auth/SessionManager.php
class SessionManager
{
    private const MAX_SESSIONS = 3; // Per user
    
    public function login(User $user, Request $request): string
    {
        // Check concurrent sessions
        $this->enforceSessionLimit($user);
        
        // Create session
        $sessionId = $request->session()->getId();
        
        UserSession::create([
            'user_id' => $user->id,
            'session_id' => $sessionId,
            'ip_address' => $request->ip(),
            'user_agent' => $request->userAgent(),
            'device_fingerprint' => $this->getDeviceFingerprint($request),
            'last_activity' => now(),
            'is_current' => true,
        ]);
        
        // Regenerate session ID for security
        $request->session()->regenerate(true);
        
        return $request->session()->getId();
    }
    
    public function logout(User $user, string $sessionId = null): void
    {
        if ($sessionId) {
            UserSession::where('user_id', $user->id)
                ->where('session_id', $sessionId)
                ->delete();
        } else {
            UserSession::where('user_id', $user->id)->delete();
        }
    }
    
    private function enforceSessionLimit(User $user): void
    {
        $sessions = UserSession::where('user_id', $user->id)
            ->orderBy('last_activity', 'desc')
            ->get();
            
        if ($sessions->count() >= self::MAX_SESSIONS) {
            // Revoke oldest
            $oldest = $sessions->last();
            $this->revokeSession($oldest->session_id);
        }
    }
    
    private function revokeSession(string $sessionId): void
    {
        // Remove from Redis
        Redis::del('laravel_session:' . $sessionId);
        UserSession::where('session_id', $sessionId)->delete();
    }
    
    private function getDeviceFingerprint(Request $request): string
    {
        return hash('sha256', $request->ip() . '|' . $request->userAgent());
    }
}
```

## API Key Management (Machine-to-Machine)

```php
// auth/ApiKeyManager.php
class ApiKeyManager
{
    public function generate(string $name, array $scopes, int $userId): array
    {
        $key = 'pk_' . bin2hex(random_bytes(24));
        $hash = hash('sha256', $key);
        $prefix = substr($key, 0, 8);
        
        ApiKey::create([
            'user_id' => $userId,
            'name' => $name,
            'key_hash' => $hash,
            'key_prefix' => $prefix,
            'scopes' => $scopes,
            'expires_at' => now()->addYear(),
        ]);
        
        return ['key' => $key, 'prefix' => $prefix]; // Only time full key shown
    }
    
    public function validate(string $key): ?ApiKey
    {
        $prefix = substr($key, 0, 8);
        $hash = hash('sha256', $key);
        
        $apiKey = ApiKey::where('key_prefix', $prefix)
            ->where('key_hash', $hash)
            ->where('revoked', false)
            ->where(function ($q) {
                $q->whereNull('expires_at')->orWhere('expires_at', '>', now());
            })
            ->first();
            
        if ($apiKey) {
            $apiKey->update(['last_used_at' => now()]);
        }
        
        return $apiKey;
    }
    
    public function revoke(int $keyId, int $userId): bool
    {
        return ApiKey::where('id', $keyId)
            ->where('user_id', $userId)
            ->update(['revoked' => true]);
    }
}
```

## Testing

```php
// auth/JwtTokenManagerTest.php
class JwtTokenManagerTest extends TestCase
{
    public function test_access_token_creation_and_validation()
    {
        $user = User::factory()->create(['roles' => ['cashier']]);
        $manager = new JwtTokenManager();
        
        $token = $manager->createAccessToken($user);
        $payload = $manager->validateAccessToken($token);
        
        $this->assertEquals($user->id, $payload['sub']);
        $this->assertEquals('access', $payload['type']);
        $this->assertContains('cashier', $payload['roles']);
    }
    
    public function test_expired_token_throws_exception()
    {
        $manager = new JwtTokenManager();
        $token = JWT::encode(['exp' => time() - 100], $manager->getPrivateKey(), 'RS256');
        
        $this->expectException(TokenExpiredException::class);
        $manager->validateAccessToken($token);
    }
    
    public function test_refresh_token_rotation()
    {
        $user = User::factory()->create();
        $manager = new JwtTokenManager();
        $blacklist = new TokenBlacklist();
        
        $refreshToken = $manager->createRefreshToken($user, 'device-1');
        $payload = $manager->validateRefreshToken($refreshToken);
        
        // Use refresh token
        $newAccessToken = $manager->createAccessToken($user);
        $newRefreshToken = $manager->createRefreshToken($user, 'device-1');
        
        // Old refresh token should be blacklisted
        $blacklist->blacklist($payload['jti'], $manager->getRefreshTtl());
        $this->assertTrue($blacklist->isBlacklisted($payload['jti']));
    }
}
```