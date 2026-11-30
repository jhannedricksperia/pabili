---
name: encryption
description: Encryption patterns - data at rest, data in transit, key management, envelope encryption, and crypto best practices
---

# Encryption Skill

## Purpose
Complete encryption implementation for data protection - symmetric/asymmetric encryption, envelope encryption, key management, and compliance-ready patterns.

## Encryption at Rest

### Application-Level Encryption
```php
// encryption/FieldEncryption.php
namespace App\Encryption;

use Defuse\Crypto\Crypto;
use Defuse\Crypto\Key;
use Defuse\Crypto\Exception\WrongKeyOrModifiedCiphertextException;

class FieldEncryption
{
    private Key $key;
    private string $keyId;

    public function __construct(?string $keyId = null)
    {
        $this->keyId = $keyId ?? config('encryption.current_key_id');
        $keyMaterial = config("encryption.keys.{$this->keyId}");
        $this->key = Key::loadFromAsciiSafeString($keyMaterial);
    }

    public function encrypt(string $plaintext): string
    {
        // Returns base64 encoded ciphertext with key ID prefix
        $ciphertext = Crypto::encrypt($plaintext, $this->key);
        return $this->keyId . ':' . $ciphertext;
    }

    public function decrypt(string $ciphertext): string
    {
        // Format: keyId:ciphertext
        [$keyId, $actualCiphertext] = explode(':', $ciphertext, 2);
        
        if ($keyId !== $this->keyId) {
            // Key rotation: load old key
            $oldKeyMaterial = config("encryption.keys.{$keyId}");
            if (!$oldKeyMaterial) {
                throw new \Exception("Unknown key ID: {$keyId}");
            }
            $key = Key::loadFromAsciiSafeString($oldKeyMaterial);
        } else {
            $key = $this->key;
        }

        try {
            return Crypto::decrypt($actualCiphertext, $key);
        } catch (WrongKeyOrModifiedCiphertextException $e) {
            throw new \Exception('Decryption failed: data corrupted or wrong key');
        }
    }

    public function encryptField(string $value): string
    {
        if (empty($value)) return $value;
        return $this->encrypt($value);
    }

    public function decryptField(string $value): string
    {
        if (empty($value) || !str_contains($value, ':')) return $value;
        return $this->decrypt($value);
    }
}
```

### Model Encryption Trait
```php
// encryption/HasEncryptedFields.php
namespace App\Encryption;

trait HasEncryptedFields
{
    protected array $encryptedFields = [];

    public function getAttribute($key)
    {
        $value = parent::getAttribute($key);
        
        if (in_array($key, $this->encryptedFields) && $value) {
            return app(FieldEncryption::class)->decryptField($value);
        }
        
        return $value;
    }

    public function setAttribute($key, $value)
    {
        if (in_array($key, $this->encryptedFields) && $value !== null) {
            $value = app(FieldEncryption::class)->encryptField($value);
        }
        
        return parent::setAttribute($key, $value);
    }
}

// Usage
class Customer extends Model
{
    use HasEncryptedFields;
    
    protected $encryptedFields = [
        'tax_id',           // TIN/SSN
        'phone',            // PII
        'email',            // PII
        'address',          // PII
        'bank_account',     // Financial
        'credit_card_token', // Payment
    ];
}
```

### Database Column Encryption (MySQL)
```sql
-- Use MySQL built-in encryption for columns
ALTER TABLE customers 
MODIFY COLUMN tax_id VARBINARY(256),
MODIFY COLUMN phone VARBINARY(256);

-- Encryption functions
INSERT INTO customers (tax_id, phone) 
VALUES (AES_ENCRYPT('123-456-789', UNHEX('your-32-byte-key-here')),
        AES_ENCRYPT('+639123456789', UNHEX('your-32-byte-key-here')));

SELECT AES_DECRYPT(tax_id, UNHEX('your-32-byte-key-here')) as tax_id FROM customers;
```

## Encryption in Transit

### TLS Configuration
```nginx
# Nginx SSL config
server {
    listen 443 ssl http2;
    server_name api.pabili.com;
    
    ssl_certificate /etc/ssl/certs/pabili.com.crt;
    ssl_certificate_key /etc/ssl/private/pabili.com.key;
    
    # Modern TLS config
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305;
    ssl_prefer_server_ciphers off;
    
    # HSTS
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
    
    # OCSP Stapling
    ssl_stapling on;
    ssl_stapling_verify on;
    resolver 8.8.8.8 8.8.4.4 valid=300s;
    resolver_timeout 5s;
    
    # Security headers
    add_header X-Frame-Options DENY;
    add_header X-Content-Type-Options nosniff;
    add_header X-XSS-Protection "1; mode=block";
    add_header Referrer-Policy "strict-origin-when-cross-origin";
}
```

### Certificate Pinning (Mobile)
```kotlin
// Android Network Security Config
// res/xml/network_security_config.xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <domain-config cleartextTrafficPermitted="false">
        <domain includeSubdomains="true">api.pabili.com</domain>
        <pin-set expiration="2026-12-31">
            <pin algorithm="SHA-256">BASE64_ENCODED_SHA256_OF_CERT</pin>
            <pin algorithm="SHA-256">BASE64_ENCODED_SHA256_OF_BACKUP_CERT</pin>
        </pin-set>
    </domain-config>
    
    <debug-overrides>
        <trust-anchors>
            <certificates src="user"/>
        </trust-anchors>
    </debug-overrides>
</network-security-config>
```

```kotlin
// OkHttp with Certificate Pinning
val client = OkHttpClient.Builder()
    .certificatePinner(
        CertificatePinner.Builder()
            .add("api.pabili.com", "sha256/BASE64_ENCODED_SHA256_OF_CERT")
            .add("api.pabili.com", "sha256/BASE64_ENCODED_SHA256_OF_BACKUP_CERT")
            .build()
    )
    .build()
```

## Key Management

### Key Rotation Strategy
```php
// encryption/KeyManager.php
namespace App\Encryption;

class KeyManager
{
    private const KEY_VERSIONS = 3; // Keep 3 versions for rotation
    
    public function rotateKey(): string
    {
        $newKeyId = 'key_' . date('Y_m') . '_' . bin2hex(random_bytes(4));
        $newKey = Key::createNewRandomKey();
        
        // Store new key (in production: use HSM, Vault, AWS KMS, etc.)
        $this->storeKey($newKeyId, $newKey);
        
        // Update config to use new key
        config(['encryption.current_key_id' => $newKeyId]);
        
        // Schedule re-encryption of existing data
        $this->scheduleReencryption($newKeyId);
        
        // Cleanup old keys beyond retention
        $this->cleanupOldKeys();
        
        return $newKeyId;
    }
    
    public function reencryptField(string $ciphertext, string $newKeyId): string
    {
        [$oldKeyId, $actualCiphertext] = explode(':', $ciphertext, 2);
        
        if ($oldKeyId === $newKeyId) {
            return $ciphertext; // Already using current key
        }
        
        // Decrypt with old key
        $oldKey = $this->loadKey($oldKeyId);
        $plaintext = Crypto::decrypt($actualCiphertext, $oldKey);
        
        // Encrypt with new key
        $newKey = $this->loadKey($newKeyId);
        $newCiphertext = Crypto::encrypt($plaintext, $newKey);
        
        return $newKeyId . ':' . $newCiphertext;
    }
    
    private function storeKey(string $keyId, Key $key): void
    {
        // In production: store in HashiCorp Vault, AWS KMS, Azure Key Vault, etc.
        // For file-based: encrypt key with master key before storage
        $masterKey = $this->getMasterKey();
        $encryptedKey = Crypto::encrypt($key->saveToAsciiSafeString(), $masterKey);
        
        file_put_contents(storage_path("keys/{$keyId}.key"), $encryptedKey);
    }
    
    private function loadKey(string $keyId): Key
    {
        $encryptedKey = file_get_contents(storage_path("keys/{$keyId}.key"));
        $masterKey = $this->getMasterKey();
        $keyMaterial = Crypto::decrypt($encryptedKey, $masterKey);
        return Key::loadFromAsciiSafeString($keyMaterial);
    }
    
    private function getMasterKey(): Key
    {
        // Master key from env or HSM
        $masterKeyMaterial = env('ENCRYPTION_MASTER_KEY');
        return Key::loadFromAsciiSafeString($masterKeyMaterial);
    }
}
```

### Envelope Encryption (Large Data)
```php
// encryption/EnvelopeEncryption.php
namespace App\Encryption;

use Defuse\Crypto\Crypto;
use Defuse\Crypto\Key;

class EnvelopeEncryption
{
    private Key $masterKey;
    
    public function __construct()
    {
        $masterKeyMaterial = env('ENCRYPTION_MASTER_KEY');
        $this->masterKey = Key::loadFromAsciiSafeString($masterKeyMaterial);
    }
    
    // Encrypt large files/data
    public function encryptLargeData(string $data): array
    {
        // Generate random data encryption key (DEK)
        $dek = Key::createNewRandomKey();
        
        // Encrypt data with DEK
        $encryptedData = Crypto::encrypt($data, $dek);
        
        // Encrypt DEK with master key (KEK)
        $encryptedDek = Crypto::encrypt($dek->saveToAsciiSafeString(), $this->masterKey);
        
        return [
            'encrypted_data' => $encryptedData,
            'encrypted_dek' => $encryptedDek,
            'algorithm' => 'AES-256-GCM',
        ];
    }
    
    public function decryptLargeData(array $envelope): string
    {
        // Decrypt DEK with master key
        $dekMaterial = Crypto::decrypt($envelope['encrypted_dek'], $this->masterKey);
        $dek = Key::loadFromAsciiSafeString($dekMaterial);
        
        // Decrypt data with DEK
        return Crypto::decrypt($envelope['encrypted_data'], $dek);
    }
    
    // Streaming encryption for very large files
    public function encryptStream(resource $input, resource $output): string
    {
        $dek = Key::createNewRandomKey();
        $encryptedDek = Crypto::encrypt($dek->saveToAsciiSafeString(), $this->masterKey);
        
        // Write encrypted DEK as header (length-prefixed)
        $dekBytes = $encryptedDek;
        fwrite($output, pack('N', strlen($dekBytes)));
        fwrite($output, $dekBytes);
        
        // Stream encrypt
        $iv = random_bytes(12); // GCM nonce
        fwrite($output, $iv);
        
        $cipher = 'aes-256-gcm';
        $context = stream_filter_append($input, 'mcrypt.generic', STREAM_FILTER_READ, [
            'cipher' => $cipher,
            'key' => $dek->getBinaryKey(),
            'iv' => $iv,
            'mode' => 'stream',
        ]);
        
        // Tag will be at end
        stream_copy_to_stream($input, $output);
        
        return $encryptedDek;
    }
}
```

## Hashing & Key Derivation

### Password Hashing
```php
// encryption/PasswordHasher.php
namespace App\Encryption;

class PasswordHasher
{
    public function hash(string $password): string
    {
        // Argon2id (recommended)
        return password_hash($password, PASSWORD_ARGON2ID, [
            'memory_cost' => 65536, // 64 MB
            'time_cost' => 4,       // 4 iterations
            'threads' => 3,         // Parallel threads
        ]);
    }
    
    public function verify(string $password, string $hash): bool
    {
        return password_verify($password, $hash);
    }
    
    public function needsRehash(string $hash): bool
    {
        return password_needs_rehash($hash, PASSWORD_ARGON2ID, [
            'memory_cost' => 65536,
            'time_cost' => 4,
            'threads' => 3,
        ]);
    }
    
    // Upgrade hash on login
    public function upgradeHash(User $user, string $password): void
    {
        if ($this->needsRehash($user->password)) {
            $user->update(['password' => $this->hash($password)]);
        }
    }
}
```

### Key Derivation (PBKDF2/HKDF)
```php
// encryption/KeyDerivation.php
class KeyDerivation
{
    // PBKDF2 for password-based key derivation
    public function deriveKeyPbkdf2(string $password, string $salt, int $iterations = 100000, int $keyLength = 32): string
    {
        return hash_pbkdf2('sha256', $password, $salt, $iterations, $keyLength, true);
    }
    
    // HKDF for key expansion
    public function deriveKeyHkdf(string $inputKey, string $salt, string $info, int $length = 32): string
    {
        return hash_hkdf('sha256', $inputKey, $length, $info, $salt);
    }
    
    // Generate encryption key from password
    public function generateKeyFromPassword(string $password): array
    {
        $salt = random_bytes(32);
        $key = $this->deriveKeyPbkdf2($password, $salt, 200000, 32);
        
        return [
            'key' => base64_encode($key),
            'salt' => base64_encode($salt),
        ];
    }
}
```

## Digital Signatures

```php
// encryption/Signer.php
namespace App\Encryption;

use Defuse\Crypto\Crypto;
use Defuse\Crypto\Key;

class Signer
{
    private Key $privateKey;
    private Key $publicKey;
    
    public function __construct()
    {
        $privateKeyMaterial = file_get_contents(config('signing.private_key_path'));
        $publicKeyMaterial = file_get_contents(config('signing.public_key_path'));
        
        $this->privateKey = Key::loadFromAsciiSafeString($privateKeyMaterial);
        $this->publicKey = Key::loadFromAsciiSafeString($publicKeyMaterial);
    }
    
    public function sign(string $data): string
    {
        // Using Ed25519 via libsodium (via defuse/php-encryption)
        return Crypto::sign($data, $this->privateKey);
    }
    
    public function verify(string $data, string $signature): bool
    {
        try {
            return Crypto::verify($data, $signature, $this->publicKey);
        } catch (\Exception $e) {
            return false;
        }
    }
    
    // Detached signature for API requests
    public function signRequest(string $method, string $path, string $body, int $timestamp): string
    {
        $payload = "{$method}\n{$path}\n{$body}\n{$timestamp}";
        return $this->sign($payload);
    }
    
    public function verifyRequest(string $method, string $path, string $body, int $timestamp, string $signature): bool
    {
        $payload = "{$method}\n{$path}\n{$body}\n{$timestamp}";
        
        // Check timestamp freshness (5 min window)
        if (abs(time() - $timestamp) > 300) {
            return false;
        }
        
        return $this->verify($payload, $signature);
    }
}
```

## Compliance & Audit

### Encryption Inventory
```php
// encryption/EncryptionAudit.php
class EncryptionAudit
{
    public function generateReport(): array
    {
        return [
            'data_at_rest' => [
                'database' => $this->auditDatabaseEncryption(),
                'files' => $this->auditFileEncryption(),
                'backups' => $this->auditBackupEncryption(),
            ],
            'data_in_transit' => [
                'api' => $this->auditApiTls(),
                'database_connections' => $this->auditDbConnections(),
                'internal_services' => $this->auditServiceMesh(),
            ],
            'key_management' => [
                'rotation_policy' => $this->getKeyRotationPolicy(),
                'key_storage' => $this->getKeyStorageDetails(),
                'access_control' => $this->getKeyAccessControl(),
            ],
            'algorithms' => [
                'symmetric' => 'AES-256-GCM',
                'asymmetric' => 'RSA-4096 / Ed25519',
                'hashing' => 'Argon2id / SHA-256',
                'kdf' => 'PBKDF2 / HKDF',
            ],
            'compliance' => [
                'pci_dss' => $this->checkPciCompliance(),
                'gdpr' => $this->checkGdprCompliance(),
                'pdpa_ph' => $this->checkPdpaCompliance(),
            ],
        ];
    }
    
    private function auditDatabaseEncryption(): array
    {
        // Check each table/column for encryption
        return [
            'customers.tax_id' => 'AES-256-GCM (application)',
            'customers.bank_account' => 'AES-256-GCM (application)',
            'payments.card_token' => 'AES-256-GCM (application)',
            'users.password' => 'Argon2id',
        ];
    }
}
```

## Testing

```php
// encryption/FieldEncryptionTest.php
class FieldEncryptionTest extends TestCase
{
    public function test_encrypt_decrypt_roundtrip()
    {
        $encryption = new FieldEncryption();
        $plaintext = "Sensitive data: 123-45-6789";
        
        $ciphertext = $encryption->encrypt($plaintext);
        $decrypted = $encryption->decrypt($ciphertext);
        
        $this->assertEquals($plaintext, $decrypted);
        $this->assertNotEquals($plaintext, $ciphertext);
        $this->assertStringContainsString(':', $ciphertext);
    }
    
    public function test_model_encrypted_fields()
    {
        $customer = Customer::create([
            'name' => 'John Doe',
            'tax_id' => '123-456-789',
            'phone' => '+639123456789',
        ]);
        
        // Verify encrypted in database
        $this->assertNotEquals('123-456-789', $customer->getRawOriginal('tax_id'));
        $this->assertStringContainsString(':', $customer->getRawOriginal('tax_id'));
        
        // Verify decrypted on access
        $this->assertEquals('123-456-789', $customer->tax_id);
        $this->assertEquals('+639123456789', $customer->phone);
    }
    
    public function test_envelope_encryption()
    {
        $envelope = new EnvelopeEncryption();
        $data = str_repeat('x', 100000); // 100KB
        
        $encrypted = $envelope->encryptLargeData($data);
        $decrypted = $envelope->decryptLargeData($encrypted);
        
        $this->assertEquals($data, $decrypted);
    }
}
```