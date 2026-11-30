---
name: audit-logging
description: Audit logging patterns - structured logging, tamper-proof logs, compliance requirements, log aggregation, and retention policies
---

# Audit Logging Skill

## Purpose
Complete audit logging implementation for compliance and security - structured event logging, tamper-proof storage, log aggregation, and retention policies.

## Structured Audit Events

### Event Schema
```php
// audit/AuditEvent.php
namespace App\Audit;

use Illuminate\Contracts\Support\Arrayable;

readonly class AuditEvent implements Arrayable
{
    public function __construct(
        public string $eventId,           // UUID
        public string $eventType,         // Domain.Event (e.g., "sale.created", "user.login")
        public string $category,          // security, business, system, compliance
        public string $action,            // create, read, update, delete, login, logout, export
        public string $outcome,           // success, failure, error
        public ?string $userId,           // Actor
        public ?string $impersonatedBy,   // If acting on behalf
        public string $ipAddress,
        public string $userAgent,
        public string $correlationId,     // Request ID for tracing
        public ?string $sessionId,
        public array $resource,           // {type: "sale", id: "123", name: "Invoice #001"}
        public array $changes,            // Old/new values for updates
        public array $metadata,           // Additional context
        public int $severity,             // 1=info, 2=warning, 3=critical
        public \DateTimeImmutable $timestamp,
        public ?string $requestId,        // HTTP request ID
        public ?string $traceId,          // Distributed trace ID
    ) {}

    public function toArray(): array
    {
        return [
            'event_id' => $this->eventId,
            'event_type' => $this->eventType,
            'category' => $this->category,
            'action' => $this->action,
            'outcome' => $this->outcome,
            'user_id' => $this->userId,
            'impersonated_by' => $this->impersonatedBy,
            'ip_address' => $this->ipAddress,
            'user_agent' => $this->userAgent,
            'correlation_id' => $this->correlationId,
            'session_id' => $this->sessionId,
            'resource' => $this->resource,
            'changes' => $this->changes,
            'metadata' => $this->metadata,
            'severity' => $this->severity,
            'timestamp' => $this->timestamp->format(\DateTimeInterface::ATOM),
            'request_id' => $this->requestId,
            'trace_id' => $this->traceId,
        ];
    }
    
    public function toJson(): string
    {
        return json_encode($this->toArray(), JSON_THROW_ON_ERROR);
    }
}
```

### Audit Logger Service
```php
// audit/AuditLogger.php
namespace App\Audit;

use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class AuditLogger
{
    private const CHANNEL = 'audit';
    
    public function log(AuditEvent $event): void
    {
        // Write to dedicated audit channel
        Log::channel(self::CHANNEL)->info($event->eventType, $event->toArray());
        
        // Also write to tamper-proof store
        $this->writeToImmutableStore($event);
    }
    
    public function logSecurity(
        string $eventType,
        string $action,
        string $outcome,
        array $resource = [],
        array $metadata = [],
        int $severity = 2
    ): void {
        $event = $this->buildEvent($eventType, $action, $outcome, $resource, $metadata, $severity, 'security');
        $this->log($event);
    }
    
    public function logBusiness(
        string $eventType,
        string $action,
        string $outcome,
        array $resource = [],
        array $changes = [],
        array $metadata = [],
        int $severity = 1
    ): void {
        $event = $this->buildEvent($eventType, $action, $outcome, $resource, $metadata, $severity, 'business');
        $event = new AuditEvent(
            eventId: $event->eventId,
            eventType: $event->eventType,
            category: $event->category,
            action: $event->action,
            outcome: $event->outcome,
            userId: $event->userId,
            impersonatedBy: $event->impersonatedBy,
            ipAddress: $event->ipAddress,
            userAgent: $event->userAgent,
            correlationId: $event->correlationId,
            sessionId: $event->sessionId,
            resource: $event->resource,
            changes: $changes,
            metadata: $event->metadata,
            severity: $event->severity,
            timestamp: $event->timestamp,
            requestId: $event->requestId,
            traceId: $event->traceId,
        );
        $this->log($event);
    }
    
    private function buildEvent(
        string $eventType,
        string $action,
        string $outcome,
        array $resource,
        array $metadata,
        int $severity,
        string $category
    ): AuditEvent {
        $user = auth()->user();
        
        return new AuditEvent(
            eventId: (string) Str::uuid(),
            eventType: $eventType,
            category: $category,
            action: $action,
            outcome: $outcome,
            userId: $user?->id ? (string) $user->id : null,
            impersonatedBy: session('impersonated_by'),
            ipAddress: request()->ip() ?? 'unknown',
            userAgent: request()->userAgent() ?? 'unknown',
            correlationId: request()->header('X-Correlation-ID') ?? (string) Str::uuid(),
            sessionId: session()->getId(),
            resource: $resource,
            changes: [],
            metadata: array_merge($metadata, [
                'app_version' => config('app.version'),
                'environment' => config('app.env'),
            ]),
            severity: $severity,
            timestamp: new \DateTimeImmutable(),
            requestId: request()->header('X-Request-ID'),
            traceId: request()->header('X-B3-TraceId'),
        );
    }
    
    private function writeToImmutableStore(AuditEvent $event): void
    {
        // Write to append-only store (CloudWatch, Elasticsearch, etc.)
        // This is a placeholder for implementation
        AuditLogEntry::create([
            'event_id' => $event->eventId,
            'event_type' => $event->eventType,
            'category' => $event->category,
            'payload' => $event->toJson(),
            'created_at' => $event->timestamp,
        ]);
    }
}
```

### Automatic Model Auditing
```php
// audit/Auditable.php
namespace App\Audit;

trait Auditable
{
    protected static function bootAuditable(): void
    {
        static::created(function ($model) {
            app(AuditLogger::class)->logBusiness(
                eventType: strtolower(class_basename($model)) . '.created',
                action: 'create',
                outcome: 'success',
                resource: [
                    'type' => class_basename($model),
                    'id' => (string) $model->getKey(),
                    'name' => $model->getAuditName(),
                ],
                metadata: $model->getAuditMetadata(),
            );
        });
        
        static::updated(function ($model) {
            $changes = $model->getAuditChanges();
            if (!empty($changes)) {
                app(AuditLogger::class)->logBusiness(
                    eventType: strtolower(class_basename($model)) . '.updated',
                    action: 'update',
                    outcome: 'success',
                    resource: [
                        'type' => class_basename($model),
                        'id' => (string) $model->getKey(),
                        'name' => $model->getAuditName(),
                    ],
                    changes: $changes,
                    metadata: $model->getAuditMetadata(),
                );
            }
        });
        
        static::deleted(function ($model) {
            app(AuditLogger::class)->logBusiness(
                eventType: strtolower(class_basename($model)) . '.deleted',
                action: 'delete',
                outcome: 'success',
                resource: [
                    'type' => class_basename($model),
                    'id' => (string) $model->getKey(),
                    'name' => $model->getAuditName(),
                ],
                metadata: $model->getAuditMetadata(),
            );
        });
    }
    
    public function getAuditName(): string
    {
        return $this->name ?? $this->invoice_number ?? $this->getKey();
    }
    
    public function getAuditMetadata(): array
    {
        return [];
    }
    
    public function getAuditChanges(): array
    {
        $changes = [];
        foreach ($this->getDirty() as $attribute => $newValue) {
            $oldValue = $this->getOriginal($attribute);
            if ($oldValue !== $newValue) {
                $changes[] = [
                    'field' => $attribute,
                    'old' => $this->serializeAuditValue($oldValue),
                    'new' => $this->serializeAuditValue($newValue),
                ];
            }
        }
        return $changes;
    }
    
    private function serializeAuditValue(mixed $value): mixed
    {
        if ($value instanceof \DateTimeInterface) {
            return $value->format(\DateTimeInterface::ATOM);
        }
        if (is_object($value)) {
            return (string) $value;
        }
        return $value;
    }
}

// Usage
class Sale extends Model
{
    use Auditable;
    
    public function getAuditMetadata(): array
    {
        return [
            'store_id' => $this->store_id,
            'customer_id' => $this->customer_id,
            'total_amount' => $this->total_amount,
        ];
    }
}
```

## Tamper-Proof Logging

### Hash-Chained Logs
```php
// audit/TamperProofLogger.php
namespace App\Audit;

class TamperProofLogger
{
    private const CHAIN_KEY = 'audit_chain_hash';
    
    public function write(AuditEvent $event): void
    {
        $previousHash = $this->getLastHash();
        $eventData = $event->toJson();
        
        // Create hash chain: hash(previous_hash + event_data)
        $chainHash = hash('sha256', $previousHash . $eventData);
        
        // Store event with chain hash
        AuditLogEntry::create([
            'event_id' => $event->eventId,
            'event_type' => $event->eventType,
            'category' => $event->category,
            'payload' => $eventData,
            'previous_hash' => $previousHash,
            'chain_hash' => $chainHash,
            'sequence_number' => $this->getNextSequence(),
            'created_at' => $event->timestamp,
        ]);
        
        // Update last hash
        $this->setLastHash($chainHash);
    }
    
    public function verifyIntegrity(): VerificationResult
    {
        $entries = AuditLogEntry::orderBy('sequence_number')->get();
        $expectedHash = '';
        $errors = [];
        
        foreach ($entries as $index => $entry) {
            $computedHash = hash('sha256', $expectedHash . $entry->payload);
            
            if ($computedHash !== $entry->chain_hash) {
                $errors[] = [
                    'sequence' => $entry->sequence_number,
                    'event_id' => $entry->event_id,
                    'expected' => $computedHash,
                    'actual' => $entry->chain_hash,
                ];
            }
            
            if ($entry->previous_hash !== $expectedHash && $index > 0) {
                $errors[] = [
                    'sequence' => $entry->sequence_number,
                    'error' => 'Broken chain link',
                    'expected_previous' => $expectedHash,
                    'actual_previous' => $entry->previous_hash,
                ];
            }
            
            $expectedHash = $entry->chain_hash;
        }
        
        return new VerificationResult(
            valid: empty($errors),
            errors: $errors,
            totalChecked: $entries->count(),
        );
    }
    
    private function getLastHash(): string
    {
        return Cache::get(self::CHAIN_KEY, '');
    }
    
    private function setLastHash(string $hash): void
    {
        Cache::forever(self::CHAIN_KEY, $hash);
    }
    
    private function getNextSequence(): int
    {
        return (AuditLogEntry::max('sequence_number') ?? 0) + 1;
    }
}
```

### WORM Storage (Write Once Read Many)
```php
// audit/WormStorage.php
namespace App\Audit;

class WormStorage
{
    public function write(AuditEvent $event): void
    {
        // Write to immutable storage
        // Options:
        // 1. AWS S3 with Object Lock (Compliance mode)
        // 2. Azure Immutable Blob Storage
        // 3. Google Cloud Storage with Object Versioning + Retention Policy
        // 4. Append-only database table with triggers
        // 5. Blockchain/ledger (AWS QLDB)
        
        $this->writeToS3($event);
        $this->writeToDatabase($event);
    }
    
    private function writeToS3(AuditEvent $event): void
    {
        $key = "audit-logs/{$event->timestamp->format('Y/m/d')}/{$event->eventId}.json";
        
        Storage::disk('s3-audit')->put($key, $event->toJson(), [
            'ContentType' => 'application/json',
            'Metadata' => [
                'event-type' => $event->eventType,
                'category' => $event->category,
                'user-id' => $event->userId ?? '',
            ],
        ]);
        
        // S3 Object Lock requires bucket-level configuration
    }
    
    private function writeToDatabase(AuditEvent $event): void
    {
        DB::table('audit_log_immutable')->insert([
            'event_id' => $event->eventId,
            'payload' => $event->toJson(),
            'created_at' => $event->timestamp,
        ]);
        
        // Database trigger prevents UPDATE/DELETE
    }
}
```

## Log Aggregation & Search

### Elasticsearch Integration
```php
// audit/ElasticsearchAuditLogger.php
namespace App\Audit;

use Elastic\Elasticsearch\Client;

class ElasticsearchAuditLogger
{
    private Client $client;
    private string $indexPrefix = 'pabili-audit';
    
    public function __construct(Client $client)
    {
        $this->client = $client;
    }
    
    public function index(AuditEvent $event): void
    {
        $index = $this->indexPrefix . '-' . $event->timestamp->format('Y.m.d');
        
        $this->client->index([
            'index' => $index,
            'id' => $event->eventId,
            'body' => array_merge($event->toArray(), [
                '@timestamp' => $event->timestamp->format(\DateTimeInterface::ATOM),
            ]),
        ]);
    }
    
    public function search(array $criteria, int $size = 100): array
    {
        $query = $this->buildQuery($criteria);
        
        $response = $this->client->search([
            'index' => $this->indexPrefix . '-*',
            'body' => [
                'query' => $query,
                'sort' => [['@timestamp' => ['order' => 'desc']]],
                'size' => $size,
            ],
        ]);
        
        return $response->asArray()['hits']['hits'];
    }
    
    private function buildQuery(array $criteria): array
    {
        $must = [];
        
        if (!empty($criteria['user_id'])) {
            $must[] = ['term' => ['user_id' => $criteria['user_id']]];
        }
        
        if (!empty($criteria['event_type'])) {
            $must[] = ['wildcard' => ['event_type' => $criteria['event_type'] . '*']];
        }
        
        if (!empty($criteria['category'])) {
            $must[] = ['term' => ['category' => $criteria['category']]];
        }
        
        if (!empty($criteria['outcome'])) {
            $must[] = ['term' => ['outcome' => $criteria['outcome']]];
        }
        
        if (!empty($criteria['ip_address'])) {
            $must[] = ['term' => ['ip_address' => $criteria['ip_address']]];
        }
        
        if (!empty($criteria['date_from']) || !empty($criteria['date_to'])) {
            $range = [];
            if (!empty($criteria['date_from'])) $range['gte'] = $criteria['date_from'];
            if (!empty($criteria['date_to'])) $range['lte'] = $criteria['date_to'];
            $must[] = ['range' => ['@timestamp' => $range]];
        }
        
        if (!empty($criteria['resource_id'])) {
            $must[] = ['term' => ['resource.id' => $criteria['resource_id']]];
        }
        
        return ['bool' => ['must' => $must ?: [['match_all' => (object)[]]]]];
    }
}
```

### Kibana Dashboards
```json
{
  "dashboard": {
    "title": "Pabili POS Audit Logs",
    "panels": [
      {
        "title": "Security Events by Type",
        "type": "pie",
        "query": "category:security",
        "aggregation": "terms(event_type)"
      },
      {
        "title": "Failed Logins Over Time",
        "type": "line",
        "query": "category:security AND event_type:user.login AND outcome:failure",
        "interval": "1h"
      },
      {
        "title": "Data Exports",
        "type": "table",
        "query": "action:export",
        "columns": ["@timestamp", "user_id", "resource.type", "resource.id", "ip_address"]
      },
      {
        "title": "Privilege Escalation",
        "type": "table",
        "query": "category:security AND (event_type:user.role_changed OR event_type:user.permission_granted)",
        "columns": ["@timestamp", "user_id", "changes", "ip_address"]
      }
    ]
  }
}
```

## Compliance-Specific Logging

### PCI DSS Requirements
```php
// audit/PciAuditLogger.php
class PciAuditLogger
{
    public function logCardAccess(string $action, string $cardToken, array $context = []): void
    {
        // PCI DSS Requirement 10.2: Log all access to cardholder data
        app(AuditLogger::class)->logSecurity(
            eventType: 'cardholder_data.accessed',
            action: $action, // view, decrypt, tokenize
            outcome: 'success',
            resource: [
                'type' => 'card_token',
                'id' => $this->maskToken($cardToken),
            ],
            metadata: array_merge($context, [
                'pci_requirement' => '10.2',
                'data_classification' => 'cardholder',
            ]),
            severity: 3,
        );
    }
    
    public function logAdminAccess(string $adminId, string $action, array $context = []): void
    {
        // PCI DSS Requirement 10.2.2: Log all admin actions
        app(AuditLogger::class)->logSecurity(
            eventType: 'admin.action',
            action: $action,
            outcome: 'success',
            resource: [
                'type' => 'admin_user',
                'id' => $adminId,
            ],
            metadata: array_merge($context, [
                'pci_requirement' => '10.2.2',
            ]),
            severity: 2,
        );
    }
    
    public function logFailedAccess(string $userId, string $resource, string $reason): void
    {
        // PCI DSS Requirement 10.2.4: Log failed logical access attempts
        app(AuditLogger::class)->logSecurity(
            eventType: 'access.denied',
            action: 'read',
            outcome: 'failure',
            resource: [
                'type' => $resource,
            ],
            metadata: [
                'pci_requirement' => '10.2.4',
                'failure_reason' => $reason,
            ],
            severity: 2,
        );
    }
    
    private function maskToken(string $token): string
    {
        return substr($token, 0, 4) . str_repeat('*', max(0, strlen($token) - 8)) . substr($token, -4);
    }
}
```

### GDPR / PDPA (Philippines) Logging
```php
// audit/GdprAuditLogger.php
class GdprAuditLogger
{
    public function logPersonalDataAccess(string $userId, string $dataType, string $purpose): void
    {
        app(AuditLogger::class)->logBusiness(
            eventType: 'personal_data.accessed',
            action: 'read',
            outcome: 'success',
            resource: [
                'type' => 'personal_data',
                'id' => $userId,
                'data_type' => $dataType,
            ],
            metadata: [
                'gdpr_article' => 'Article 30',
                'lawful_basis' => $purpose,
                'data_subject_id' => $userId,
            ],
            severity: 1,
        );
    }
    
    public function logDataExport(string $userId, array $dataTypes, string $requestId): void
    {
        // Right to data portability (GDPR Art. 20) / PDPA Sec. 16
        app(AuditLogger::class)->logBusiness(
            eventType: 'personal_data.exported',
            action: 'export',
            outcome: 'success',
            resource: [
                'type' => 'personal_data',
                'id' => $userId,
            ],
            metadata: [
                'gdpr_article' => 'Article 20',
                'pdpa_section' => 'Section 16',
                'data_types' => $dataTypes,
                'request_id' => $requestId,
            ],
            severity: 2,
        );
    }
    
    public function logDataDeletion(string $userId, string $reason, array $deletedTypes): void
    {
        // Right to erasure (GDPR Art. 17) / PDPA Sec. 18
        app(AuditLogger::class)->logBusiness(
            eventType: 'personal_data.deleted',
            action: 'delete',
            outcome: 'success',
            resource: [
                'type' => 'personal_data',
                'id' => $userId,
            ],
            metadata: [
                'gdpr_article' => 'Article 17',
                'pdpa_section' => 'Section 18',
                'deletion_reason' => $reason,
                'deleted_data_types' => $deletedTypes,
            ],
            severity: 3,
        );
    }
    
    public function logConsentChange(string $userId, string $consentType, bool $granted): void
    {
        app(AuditLogger::class)->logBusiness(
            eventType: 'consent.changed',
            action: $granted ? 'grant' : 'revoke',
            outcome: 'success',
            resource: [
                'type' => 'consent',
                'id' => $userId,
                'consent_type' => $consentType,
            ],
            metadata: [
                'gdpr_article' => 'Article 7',
                'pdpa_section' => 'Section 13',
            ],
            severity: 1,
        );
    }
}
```

## Retention & Archival

### Retention Policy
```php
// audit/RetentionPolicy.php
class RetentionPolicy
{
    public const POLICIES = [
        // Security logs - 7 years (PCI DSS)
        'security' => [
            'retention_years' => 7,
            'archive_after_days' => 90,
            'storage_class' => 'COMPLIANCE', // S3 Object Lock
        ],
        
        // Business/Financial - 7 years (tax/audit)
        'business' => [
            'retention_years' => 7,
            'archive_after_days' => 180,
            'storage_class' => 'STANDARD_IA',
        ],
        
        // System/Operational - 1 year
        'system' => [
            'retention_years' => 1,
            'archive_after_days' => 30,
            'storage_class' => 'GLACIER',
        ],
        
        // Debug/Development - 30 days
        'debug' => [
            'retention_years' => 0,
            'retention_days' => 30,
            'storage_class' => 'STANDARD',
        ],
    ];
    
    public function applyRetention(): void
    {
        foreach (self::POLICIES as $category => $policy) {
            $this->archiveOldLogs($category, $policy);
            $this->deleteExpiredLogs($category, $policy);
        }
    }
    
    private function archiveOldLogs(string $category, array $policy): void
    {
        $cutoff = now()->subDays($policy['archive_after_days']);
        
        // Move to cold storage
        DB::table('audit_log_entries')
            ->where('category', $category)
            ->where('created_at', '<', $cutoff)
            ->where('archived', false)
            ->chunk(1000, function ($logs) use ($policy) {
                foreach ($logs as $log) {
                    $this->moveToColdStorage($log, $policy['storage_class']);
                }
                
                DB::table('audit_log_entries')
                    ->whereIn('id', collect($logs)->pluck('id'))
                    ->update(['archived' => true, 'archived_at' => now()]);
            });
    }
    
    private function deleteExpiredLogs(string $category, array $policy): void
    {
        $retentionDays = ($policy['retention_years'] ?? 0) * 365;
        $retentionDays += $policy['retention_days'] ?? 0;
        
        if ($retentionDays > 0) {
            $cutoff = now()->subDays($retentionDays);
            
            DB::table('audit_log_entries')
                ->where('category', $category)
                ->where('created_at', '<', $cutoff)
                ->where('archived', true)
                ->delete();
        }
    }
}
```

## Testing

```php
// audit/AuditLoggerTest.php
class AuditLoggerTest extends TestCase
{
    public function test_audit_event_structure()
    {
        $logger = new AuditLogger();
        
        $logger->logBusiness(
            eventType: 'sale.created',
            action: 'create',
            outcome: 'success',
            resource: ['type' => 'sale', 'id' => '123'],
            changes: [],
            metadata: ['amount' => 10000],
        );
        
        $entry = AuditLogEntry::latest()->first();
        
        $this->assertEquals('sale.created', $entry->event_type);
        $this->assertEquals('business', $entry->category);
        $payload = json_decode($entry->payload, true);
        $this->assertEquals('success', $payload['outcome']);
    }
    
    public function test_tamper_proof_chain()
    {
        $logger = new TamperProofLogger();
        
        $event1 = new AuditEvent(/* ... */);
        $event2 = new AuditEvent(/* ... */);
        
        $logger->write($event1);
        $logger->write($event2);
        
        $result = $logger->verifyIntegrity();
        $this->assertTrue($result->valid);
    }
    
    public function test_model_auditing()
    {
        $sale = Sale::factory()->create(['total_amount' => 10000]);
        
        $entry = AuditLogEntry::where('event_type', 'sale.created')->latest()->first();
        $this->assertNotNull($entry);
        
        $sale->update(['total_amount' => 15000]);
        
        $entry = AuditLogEntry::where('event_type', 'sale.updated')->latest()->first();
        $payload = json_decode($entry->payload, true);
        $this->assertEquals(10000, $payload['changes'][0]['old']);
        $this->assertEquals(15000, $payload['changes'][0]['new']);
    }
}
```