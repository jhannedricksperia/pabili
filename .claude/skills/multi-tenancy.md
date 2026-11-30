---
name: multi-tenancy
description: Multi-tenant architecture patterns, data isolation, tenant resolution, and scaling strategies
---

# Multi-Tenancy Skill

## Purpose
Patterns for building multi-tenant applications with proper data isolation, tenant resolution, and operational simplicity.

## Architecture Patterns

### 1. Shared Database, Shared Schema (Discriminator Column)
```php
// All tenants in same tables with tenant_id column
class Order extends Model
{
    protected $fillable = ['tenant_id', 'customer_id', 'total_amount', 'status'];
    
    // Global scope for automatic filtering
    protected static function booted(): void
    {
        static::addGlobalScope('tenant', function (Builder $builder) {
            $builder->where('tenant_id', tenant_id());
        });
    }
}

// Migration
$table->foreignId('tenant_id')->constrained()->cascadeOnDelete();
$table->index(['tenant_id', 'status', 'created_at']);
```

**Pros**: Simple, cost-effective | **Cons**: No hard isolation, schema changes affect all

### 2. Shared Database, Separate Schemas
```php
// Each tenant has own schema (PostgreSQL)
class TenantDatabaseManager
{
    public function createTenantSchema(string $tenantId): void
    {
        DB::statement("CREATE SCHEMA tenant_{$tenantId}");
        
        // Run migrations in tenant schema
        $this->runMigrationsInSchema("tenant_{$tenantId}");
    }
    
    public function connectToTenant(string $tenantId): void
    {
        config(['database.connections.tenant.database' => 'tenant_' . $tenantId]);
        DB::purge('tenant');
        DB::reconnect('tenant');
    }
}
```

**Pros**: Better isolation, separate permissions | **Cons**: More complex migrations

### 3. Separate Databases (Maximum Isolation)
```php
// Each tenant gets own database
class TenantDatabaseManager
{
    public function provision(string $tenantId): void
    {
        $dbName = "tenant_{$tenantId}";
        
        // Create database
        DB::statement("CREATE DATABASE {$dbName}");
        
        // Run migrations
        Artisan::call('migrate', [
            '--database' => 'tenant',
            '--path' => 'database/migrations/tenant',
        ]);
        
        // Seed defaults
        Artisan::call('db:seed', ['--database' => 'tenant']);
    }
}
```

**Pros**: Complete isolation, custom per-tenant | **Cons**: Expensive, complex operations

## Tenant Resolution

### Resolution Strategies
```php
// app/Services/TenantResolver.php
class TenantResolver
{
    public function resolve(): ?Tenant
    {
        // 1. Subdomain (app.tenant.com)
        if ($tenant = $this->resolveBySubdomain()) return $tenant;
        
        // 2. Custom domain (tenant.com)
        if ($tenant = $this->resolveByDomain()) return $tenant;
        
        // 3. Header (API)
        if ($tenant = $this->resolveByHeader()) return $tenant;
        
        // 4. JWT claim
        if ($tenant = $this->resolveByJwt()) return $tenant;
        
        // 5. Session
        if ($tenant = $this->resolveBySession()) return $tenant;
        
        return null;
    }
    
    private function resolveBySubdomain(): ?Tenant
    {
        $host = request()->getHost();
        $subdomain = explode('.', $host)[0];
        
        if (in_array($subdomain, ['www', 'app', 'api', 'admin'])) return null;
        
        return Tenant::where('subdomain', $subdomain)->first();
    }
    
    private function resolveByHeader(): ?Tenant
    {
        $tenantId = request()->header('X-Tenant-ID');
        return $tenantId ? Tenant::find($tenantId) : null;
    }
}
```

### Middleware
```php
// app/Http/Middleware/SetTenant.php
class SetTenant
{
    public function handle($request, Closure $next)
    {
        $tenant = app(TenantResolver::class)->resolve();
        
        if (!$tenant) {
            return response()->json(['error' => 'Tenant not found'], 404);
        }
        
        // Set tenant context
        app()->instance('current_tenant', $tenant);
        TenantContext::set($tenant);
        
        // Configure database connection
        $this->configureDatabase($tenant);
        
        // Set queue connection
        config(['queue.default' => "tenant_{$tenant->id}"]);
        
        // Set cache prefix
        Cache::setPrefix("tenant_{$tenant->id}:");
        
        return $next($request);
    }
    
    private function configureDatabase(Tenant $tenant): void
    {
        config([
            'database.connections.tenant.database' => "tenant_{$tenant->id}",
            'database.connections.tenant.prefix' => '',
        ]);
        
        DB::purge('tenant');
        DB::reconnect('tenant');
    }
}
```

## Data Isolation

### Automatic Scoping
```php
// Trait for models
trait BelongsToTenant
{
    protected static function booted(): void
    {
        static::creating(function (Model $model) {
            if (empty($model->tenant_id)) {
                $model->tenant_id = tenant_id();
            }
        });
        
        static::addGlobalScope('tenant', function (Builder $builder) {
            $builder->where('tenant_id', tenant_id());
        });
    }
    
    // Override for admin access
    public function scopeWithoutTenant(Builder $builder): Builder
    {
        return $builder->withoutGlobalScope('tenant');
    }
}

// Usage
class Order extends Model
{
    use BelongsToTenant;
}

// Admin can bypass
Order::withoutTenant()->get(); // All tenants
```

### Tenant Context Helper
```php
// app/Support/TenantContext.php
class TenantContext
{
    private static ?Tenant $tenant = null;
    
    public static function set(Tenant $tenant): void
    {
        self::$tenant = $tenant;
    }
    
    public static function get(): ?Tenant
    {
        return self::$tenant;
    }
    
    public static function id(): ?string
    {
        return self::$tenant?->id;
    }
    
    public static function run(Tenant $tenant, callable $callback): mixed
    {
        $previous = self::$tenant;
        self::$tenant = $tenant;
        
        try {
            return $callback();
        } finally {
            self::$tenant = $previous;
        }
    }
}

// Global helper
function tenant_id(): ?string
{
    return TenantContext::id();
}

function current_tenant(): ?Tenant
{
    return TenantContext::get();
}
```

## Tenant Provisioning

### Onboarding Flow
```php
class TenantProvisioningService
{
    public function create(CreateTenantDTO $dto): Tenant
    {
        return DB::transaction(function () use ($dto) {
            // 1. Create tenant record
            $tenant = Tenant::create([
                'name' => $dto->name,
                'subdomain' => $dto->subdomain,
                'domain' => $dto->domain,
                'plan' => $dto->plan ?? 'starter',
                'status' => 'provisioning',
                'settings' => $dto->settings ?? [],
            ]);
            
            // 2. Provision database
            $this->provisionDatabase($tenant);
            
            // 3. Create admin user
            $admin = User::create([
                'tenant_id' => $tenant->id,
                'name' => $dto->admin_name,
                'email' => $dto->admin_email,
                'password' => Hash::make($dto->admin_password),
                'role' => 'owner',
            ]);
            
            // 4. Seed default data
            $this->seedDefaults($tenant);
            
            // 5. Configure DNS (async)
            ConfigureDnsJob::dispatch($tenant);
            
            // 6. Send welcome email
            $admin->notify(new TenantWelcomeNotification($tenant));
            
            $tenant->update(['status' => 'active']);
            
            return $tenant;
        });
    }
    
    private function provisionDatabase(Tenant $tenant): void
    {
        // Option A: Shared DB with schema
        DB::statement("CREATE SCHEMA tenant_{$tenant->id}");
        
        // Run tenant migrations
        $this->migrator->run([
            '--database' => 'tenant',
            '--schema' => "tenant_{$tenant->id}",
        ]);
        
        // Option B: Separate database
        // DB::statement("CREATE DATABASE tenant_{$tenant->id}");
    }
}
```

## Cross-Tenant Operations

### Admin Access
```php
// app/Policies/TenantPolicy.php
class TenantPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->hasRole('super_admin');
    }
    
    public function impersonate(User $user, Tenant $tenant): bool
    {
        return $user->hasRole('super_admin');
    }
}

// Impersonation
class ImpersonationService
{
    public function impersonate(User $admin, Tenant $tenant): string
    {
        // Create temporary token
        $token = JWT::encode([
            'sub' => $admin->id,
            'impersonating' => $tenant->id,
            'exp' => now()->addMinutes(30)->timestamp,
        ], config('app.jwt_secret'));
        
        // Log for audit
        AuditLog::create([
            'user_id' => $admin->id,
            'action' => 'impersonate',
            'target_type' => 'tenant',
            'target_id' => $tenant->id,
        ]);
        
        return $token;
    }
}
```

### Shared Data (Reference Data)
```php
// Tables without tenant_id (countries, currencies, etc.)
class Country extends Model
{
    // No BelongsToTenant trait
    protected $table = 'shared_countries';
    
    public static function booted(): void
    {
        // No global scope
    }
}

// Access from tenant context
$countries = Country::all(); // No tenant filter
```

## Testing

```php
it('isolates data between tenants', function () {
    $tenant1 = Tenant::factory()->create();
    $tenant2 = Tenant::factory()->create();
    
    TenantContext::run($tenant1, fn () => Order::factory()->create());
    TenantContext::run($tenant2, fn () => Order::factory()->create());
    
    TenantContext::run($tenant1, function () {
        expect(Order::count())->toBe(1);
    });
    
    TenantContext::run($tenant2, function () {
        expect(Order::count())->toBe(1);
    });
});

it('admin can access all tenants', function () {
    $admin = User::factory()->superAdmin()->create();
    $tenant1 = Tenant::factory()->create();
    $tenant2 = Tenant::factory()->create();
    
    Order::factory()->for($tenant1)->create();
    Order::factory()->for($tenant2)->create();
    
    $this->actingAs($admin)
        ->getJson('/api/admin/orders')
        ->assertOk()
        ->assertJsonCount(2, 'data');
});
```