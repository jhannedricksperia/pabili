---
name: owasp-security-audit
description: OWASP security audit patterns - Top 10 vulnerabilities, code review checklists, automated scanning, and remediation
---

# OWASP Security Audit Skill

## Purpose
Complete security audit patterns based on OWASP Top 10, ASVS, and MASVS - automated scanning, manual review checklists, and remediation strategies.

## OWASP Top 10 (2021) Coverage

### A01: Broken Access Control
```php
// VULNERABLE: Missing authorization check
public function deleteOrder($id) {
    $order = Order::find($id);
    $order->delete();
    return response()->json(['success' => true]);
}

// SECURE: Policy-based authorization
public function deleteOrder($id) {
    $order = Order::findOrFail($id);
    
    // Check policy
    $this->authorize('delete', $order);
    
    // Or explicit check
    if (!auth()->user()->can('delete', $order)) {
        abort(403, 'Unauthorized');
    }
    
    $order->delete();
    return response()->json(['success' => true]);
}

// Policy
class OrderPolicy {
    public function delete(User $user, Order $order): bool {
        // Admin can delete any
        if ($user->hasRole('admin')) return true;
        
        // Owner can delete own pending orders
        return $user->id === $order->user_id && $order->status === 'pending';
    }
}
```

**Checklist:**
- [ ] All endpoints have authorization checks
- [ ] Object-level permissions enforced
- [ ] No IDOR (Insecure Direct Object References)
- [ ] Admin functions protected by role checks
- [ ] API rate limiting per user

### A02: Cryptographic Failures
```php
// VULNERABLE: Weak encryption
$encrypted = openssl_encrypt($data, 'AES-128-ECB', $key); // ECB mode!
$hash = md5($password); // MD5!

// SECURE: Strong encryption
use Defuse\Crypto\Crypto;
use Defuse\Crypto\Key;

$key = Key::createNewRandomKey();
// Store key securely (env, key management service)
$encrypted = Crypto::encrypt($data, $key);

// Password hashing
$hash = password_hash($password, PASSWORD_ARGON2ID);
// Verify
password_verify($password, $hash);
```

**Checklist:**
- [ ] TLS 1.2+ everywhere (enforce HTTPS)
- [ ] Passwords: Argon2id/bcrypt/scrypt (NOT MD5/SHA1)
- [ ] Encryption: AES-256-GCM or ChaCha20-Poly1305
- [ ] Keys: Never hardcoded, use key management
- [ ] Certificates: Valid, pinned where critical
- [ ] Sensitive data encrypted at rest

### A03: Injection
```php
// VULNERABLE: SQL Injection
$query = "SELECT * FROM users WHERE email = '$email'";

// SECURE: Parameterized queries
$user = DB::select('SELECT * FROM users WHERE email = ?', [$email]);
// OR Eloquent
$user = User::where('email', $email)->first();

// VULNERABLE: Command Injection
exec("ping $ip");

// SECURE: Validate and use safe APIs
if (filter_var($ip, FILTER_VALIDATE_IP)) {
    // Use native PHP functions instead
}

// VULNERABLE: LDAP Injection
$filter = "(&(uid=$username)(userPassword=$password))";

// SECURE: Escape LDAP
$username = ldap_escape($username, '', LDAP_ESCAPE_FILTER);
```

**Checklist:**
- [ ] All SQL uses parameterized queries
- [ ] No dynamic query building with user input
- [ ] ORM used correctly (no raw() with vars)
- [ ] Input validation on all user data
- [ ] Output encoding for XSS prevention
- [ ] Command execution avoided or sanitized

### A04: Insecure Design
```php
// VULNERABLE: Business logic flaws
public function transfer($from, $to, $amount) {
    // No validation of business rules
    $from->balance -= $amount;
    $to->balance += $amount;
    $from->save();
    $to->save();
}

// SECURE: Secure design patterns
public function transfer(Account $from, Account $to, Money $amount): void {
    // Validate business rules FIRST
    if ($from->id === $to->id) {
        throw new \InvalidArgumentException('Cannot transfer to same account');
    }
    
    if ($from->balance->lt($amount)) {
        throw new InsufficientFundsException();
    }
    
    if ($amount->lte(Money::zero())) {
        throw new \InvalidArgumentException('Amount must be positive');
    }
    
    // Atomic transaction with locking
    DB::transaction(function () use ($from, $to, $amount) {
        $from = Account::lockForUpdate()->find($from->id);
        $to = Account::lockForUpdate()->find($to->id);
        
        // Re-validate inside transaction
        if ($from->balance->lt($amount)) {
            throw new InsufficientFundsException();
        }
        
        $from->balance = $from->balance->subtract($amount);
        $to->balance = $to->balance->add($amount);
        $from->save();
        $to->save();
        
        // Audit trail
        TransferLog::create([...]);
    });
}
```

**Checklist:**
- [ ] Threat modeling performed
- [ ] Business logic validated server-side
- [ ] Secure defaults (deny by default)
- [ ] Anti-automation (CAPTCHA, rate limits)
- [ ] Idempotency for critical operations

### A05: Security Misconfiguration
```php
// VULNERABLE: Debug info in production
APP_DEBUG=true
APP_ENV=local

// SECURE: Production hardening
// .env.production
APP_DEBUG=false
APP_ENV=production
LOG_CHANNEL=stack
LOG_LEVEL=error

// Security headers middleware
class SecurityHeaders {
    public function handle($request, Closure $next) {
        $response = $next($request);
        
        $response->headers->set('X-Frame-Options', 'DENY');
        $response->headers->set('X-Content-Type-Options', 'nosniff');
        $response->headers->set('X-XSS-Protection', '1; mode=block');
        $response->headers->set('Referrer-Policy', 'strict-origin-when-cross-origin');
        $response->headers->set('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
        $response->headers->set('Content-Security-Policy', 
            "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'");
        
        // HSTS
        $response->headers->set('Strict-Transport-Security', 'max-age=31536000; includeSubDomains; preload');
        
        return $response;
    }
}

// Cookie security
Session::secure(true);
Session::httpOnly(true);
Session::sameSite('lax');
```

**Checklist:**
- [ ] Debug disabled in production
- [ ] Security headers implemented
- [ ] Default credentials changed
- [ ] Unnecessary features disabled
- [ ] Error messages don't leak info
- [ ] Directory listing disabled
- [ ] Server version hidden

### A06: Vulnerable Components
```bash
# Automated scanning
composer audit
npm audit

# CI integration
# GitHub Actions
- name: Security Audit
  run: |
    composer audit --no-dev
    npm audit --audit-level=high
```

```php
// composer.json - allow only patched versions
{
    "require": {
        "laravel/framework": "^10.0",
        "guzzlehttp/guzzle": "^7.0"
    },
    "config": {
        "allow-plugins": {
            "dealerdirect/phpcodesniffer-composer-installer": true
        }
    }
}
```

**Checklist:**
- [ ] Dependency scanning in CI/CD
- [ ] Automated updates for patches
- [ ] CVE monitoring for critical deps
- [ ] Unused dependencies removed
- [ ] Software Bill of Materials (SBOM)

### A07: Authentication Failures
```php
// VULNERABLE: Weak auth
if ($user->password === $inputPassword) { ... }

// SECURE: Strong authentication
// Rate limiting
RateLimiter::for('login', function (Request $request) {
    return Limit::perMinute(5)->by($request->ip());
});

// MFA
public function login(Request $request) {
    $credentials = $request->validate([
        'email' => 'required|email',
        'password' => 'required',
        'mfa_code' => 'sometimes|digits:6',
    ]);
    
    if (Auth::attempt(['email' => $credentials['email'], 'password' => $credentials['password']])) {
        $user = Auth::user();
        
        if ($user->mfa_enabled) {
            if (!isset($credentials['mfa_code']) || 
                !$user->verifyMfaCode($credentials['mfa_code'])) {
                return back()->withErrors(['mfa_code' => 'Invalid code']);
            }
        }
        
        $request->session()->regenerate();
        return redirect()->intended();
    }
    
    return back()->withErrors(['email' => 'Invalid credentials']);
}

// Password policy
class PasswordRules {
    public static function rules(): array {
        return [
            'required',
            'string',
            'min:12',
            'max:128',
            'regex:/[A-Z]/',      // Uppercase
            'regex:/[a-z]/',      // Lowercase
            'regex:/[0-9]/',      // Number
            'regex:/[@$!%*#?&]/', // Special char
            new NotCompromised(), // Check HaveIBeenPwned
        ];
    }
}
```

**Checklist:**
- [ ] Rate limiting on auth endpoints
- [ ] MFA for sensitive accounts
- [ ] Strong password policy
- [ ] Breached password detection
- [ ] Secure session management
- [ ] Account lockout after failures
- [ ] Password reset tokens expire

### A08: Software Integrity Failures
```yaml
# CI/CD Pipeline Security
# .github/workflows/security.yml
name: Security Pipeline
on: [push, pull_request]

jobs:
  security:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Composer Audit
        run: composer audit --no-dev
      
      - name: Static Analysis
        run: ./vendor/bin/phpstan analyse --level=5
      
      - name: Code Sniffer
        run: ./vendor/bin/phpcs --standard=PSR12
      
      - name: Dependency Check
        uses: dependency-check/Dependency-Check_Action@main
      
      - name: SAST Scan
        uses: github/codeql-action/init@v2
        with:
          languages: php
      
      - name: Container Scan
        uses: aquasecurity/trivy-action@master
        with:
          image-ref: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
```

**Checklist:**
- [ ] CI/CD pipeline integrity verified
- [ ] Signed commits/releases
- [ ] Dependency verification (hashes)
- [ ] Build reproducibility
- [ ] Supply chain security (SLSA)

### A09: Logging Failures
```php
// SECURE: Structured logging without sensitive data
use Monolog\Logger;
use Monolog\Handler\StreamHandler;
use Monolog\Processor\PsrLogMessageProcessor;

class SecurityLogger {
    private Logger $logger;
    
    public function __construct() {
        $this->logger = new Logger('security');
        $this->logger->pushHandler(new StreamHandler(storage_path('logs/security.log')));
        $this->logger->pushProcessor(new PsrLogMessageProcessor());
    }
    
    public function logAuthAttempt(string $email, bool $success, string $ip): void {
        $this->logger->info('Authentication attempt', [
            'event' => 'auth_attempt',
            'email' => $this->maskEmail($email),
            'success' => $success,
            'ip' => $ip,
            'user_agent' => request()->userAgent(),
            'timestamp' => now()->toISOString(),
        ]);
    }
    
    public function logAccessDenied(string $action, string $resource, User $user): void {
        $this->logger->warning('Access denied', [
            'event' => 'access_denied',
            'action' => $action,
            'resource' => $resource,
            'user_id' => $user->id,
            'user_roles' => $user->roles->pluck('name'),
            'ip' => request()->ip(),
        ]);
    }
    
    public function logSuspiciousActivity(string $type, array $context): void {
        $this->logger->error('Suspicious activity', array_merge([
            'event' => 'suspicious_activity',
            'type' => $type,
            'ip' => request()->ip(),
            'user_id' => auth()->id(),
        ], $context));
    }
    
    private function maskEmail(string $email): string {
        [$local, $domain] = explode('@', $email);
        return substr($local, 0, 2) . '***' . '@' . $domain;
    }
}
```

**Checklist:**
- [ ] Security events logged (auth, access, errors)
- [ ] No sensitive data in logs (passwords, tokens, PII)
- [ ] Logs centralized and monitored
- [ ] Alerting on anomalous patterns
- [ ] Log retention policy
- [ ] Log integrity (immutable storage)

### A10: SSRF
```php
// VULNERABLE: User-controlled URL fetch
$url = $request->input('url');
$content = file_get_contents($url);

// SECURE: SSRF protection
class SafeHttpClient {
    private Client $client;
    private array $blockedRanges = [
        '10.0.0.0/8',
        '172.16.0.0/12',
        '192.168.0.0/16',
        '127.0.0.0/8',
        '169.254.0.0/16', // Link-local
        '::1/128',        // IPv6 loopback
        'fe80::/10',      // IPv6 link-local
    ];
    
    public function __construct() {
        $this->client = new Client([
            'timeout' => 10,
            'verify' => true, // SSL verification
        ]);
    }
    
    public function get(string $url): Response {
        $this->validateUrl($url);
        return $this->client->get($url);
    }
    
    private function validateUrl(string $url): void {
        $parsed = parse_url($url);
        
        // Only allow HTTP/HTTPS
        if (!in_array($parsed['scheme'] ?? '', ['http', 'https'])) {
            throw new \InvalidArgumentException('Invalid scheme');
        }
        
        $host = $parsed['host'] ?? '';
        
        // Block localhost and private IPs
        $ips = gethostbynamel($host);
        if ($ips) {
            foreach ($ips as $ip) {
                if ($this->isPrivateIp($ip)) {
                    throw new \InvalidArgumentException('Access to private IPs blocked');
                }
            }
        }
        
        // Block internal hostnames
        if (preg_match('/^(localhost|local|internal|metadata|169\.254\.)/i', $host)) {
            throw new \InvalidArgumentException('Internal hostnames blocked');
        }
    }
    
    private function isPrivateIp(string $ip): bool {
        foreach ($this->blockedRanges as $range) {
            [$rangeIp, $cidr] = explode('/', $range);
            if ($this->ipInRange($ip, $rangeIp, (int)$cidr)) {
                return true;
            }
        }
        return false;
    }
}
```

## Automated Security Scanning

### SAST Tools Integration
```yaml
# .github/workflows/sast.yml
name: SAST
on: [push, pull_request]

jobs:
  phpstan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: shivammathur/setup-php@v2
        with:
          php-version: '8.2'
      - run: composer install --no-progress
      - run: ./vendor/bin/phpstan analyse --level=5 --error-format=github
      
  psalm:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: composer install --no-progress
      - run: ./vendor/bin/psalm --show-info=false
      
  larastan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: composer install --no-progress
      - run: ./vendor/bin/phpstan analyse --configuration=phpstan.neon
```

```neon
# phpstan.neon
includes:
    - ./vendor/laravel/framework/src/Illuminate/Support/Stubs.php

parameters:
    level: 5
    paths:
        - app
        - packages
    excludePaths:
        - */migrations/*
        - */tests/*
    checkMissingIterableValueType: false
    treatPhpDocTypesAsCertain: true
```

### Dependency Scanning
```bash
# OWASP Dependency Check
dependency-check --project "Pabili POS" --scan ./ --format JSON --out ./reports

# Snyk
snyk test --severity-threshold=high

# GitHub Dependabot
# .github/dependabot.yml
version: 2
updates:
  - package-ecystem: "composer"
    directory: "/"
    schedule:
      interval: "weekly"
    open-pull-requests-limit: 10
    labels:
      - "dependencies"
      - "security"
```

## Security Testing Checklist

### Pre-Deployment
- [ ] SAST scan passes (PHPStan level 5+, Psalm)
- [ ] Dependency scan clean (no critical/high CVEs)
- [ ] Container scan clean (Trivy)
- [ ] Secrets scan clean (TruffleHog, git-secrets)
- [ ] Security headers verified
- [ ] SSL/TLS configuration tested (SSL Labs A+)
- [ ] Penetration test completed (annual)

### Runtime Monitoring
- [ ] WAF rules deployed
- [ ] Anomaly detection on auth endpoints
- [ ] API abuse detection (rate limits, quotas)
- [ ] Database activity monitoring
- [ ] File integrity monitoring (FIM)

### Incident Response
- [ ] Security incident runbook documented
- [ ] Log aggregation and search (ELK/Splunk)
- [ ] Forensic readiness (disk images, memory dumps)
- [ ] Communication plan for breaches
- [ ] Regular tabletop exercises