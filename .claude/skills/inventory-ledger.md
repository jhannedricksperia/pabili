---
name: inventory-ledger
description: Inventory management patterns - stock tracking, reservations, adjustments, valuation methods, and audit trails
---

# Inventory Ledger Skill

## Purpose
Patterns for building robust inventory systems with accurate stock tracking, reservation management, and financial integration.

## Core Concepts

### Inventory vs Ledger
```
┌─────────────────────────────────────────────────────────────┐
│                    INVENTORY LEDGER                          │
│  (Immutable, append-only record of all stock movements)     │
├─────────────────────────────────────────────────────────────┤
│  Movement Types:                                            │
│  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐           │
│  │   INBOUND   │ │   OUTBOUND  │ │  INTERNAL   │           │
│  ├─────────────┤ ├─────────────┤ ├─────────────┤           │
│  │ PURCHASE    │ │ SALE        │ │ TRANSFER    │           │
│  │ RETURN      │ │ RETURN      │ │ ADJUSTMENT  │           │
│  │ TRANSFER IN │ │ TRANSFER OUT│ │ WRITE-OFF   │           │
│  │ PRODUCTION  │ │ CONSUMPTION │ │ REVALUATION │           │
│  └─────────────┘ └─────────────┘ └─────────────┘           │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                    CURRENT STOCK (Derived)                   │
│  qty_on_hand = Σ(inbound) - Σ(outbound)                     │
│  qty_available = qty_on_hand - qty_reserved                 │
└─────────────────────────────────────────────────────────────┘
```

### Movement Table
```sql
CREATE TABLE inventory_movements (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products(id),
    variant_id BIGINT REFERENCES product_variants(id),
    warehouse_id BIGINT NOT NULL REFERENCES warehouses(id),
    
    -- Movement classification
    movement_type VARCHAR(30) NOT NULL, -- purchase, sale, transfer, adjustment, etc.
    reference_type VARCHAR(50),         -- order, purchase_order, transfer, adjustment
    reference_id BIGINT,                -- Link to source document
    
    -- Quantities
    quantity INT NOT NULL,              -- Positive for inbound, negative for outbound
    unit_cost DECIMAL(15,4) NOT NULL,   -- Cost at time of movement
    total_cost DECIMAL(15,4) GENERATED ALWAYS AS (quantity * unit_cost) STORED,
    
    -- Running balances (for performance)
    qty_before INT NOT NULL,
    qty_after INT NOT NULL,
    
    -- Metadata
    batch_number VARCHAR(100),
    expiry_date DATE,
    notes TEXT,
    created_by BIGINT REFERENCES users(id),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    
    CONSTRAINT chk_qty_not_zero CHECK (quantity != 0)
);

-- Indexes
CREATE INDEX idx_movements_product_warehouse ON inventory_movements (product_id, warehouse_id, created_at);
CREATE INDEX idx_movements_reference ON inventory_movements (reference_type, reference_id);
CREATE INDEX idx_movements_type_date ON inventory_movements (movement_type, created_at);
```

## Stock Reservations

### Reservation Pattern
```php
class InventoryReservationService
{
    public function reserve(string $referenceType, int $referenceId, array $items): void
    {
        DB::transaction(function () use ($referenceType, $referenceId, $items) {
            foreach ($items as $item) {
                // Lock product row
                $product = ProductVariant::lockForUpdate()
                    ->where('id', $item['variant_id'])
                    ->where('warehouse_id', $item['warehouse_id'])
                    ->firstOrFail();
                
                $available = $product->qty_on_hand - $product->qty_reserved;
                
                if ($available < $item['quantity']) {
                    throw new InsufficientStockException(
                        product: $product->id,
                        requested: $item['quantity'],
                        available: $available
                    );
                }
                
                // Create reservation record
                StockReservation::create([
                    'reference_type' => $referenceType,
                    'reference_id' => $referenceId,
                    'product_variant_id' => $product->id,
                    'warehouse_id' => $item['warehouse_id'],
                    'quantity' => $item['quantity'],
                    'status' => 'active',
                    'expires_at' => now()->addHours(24), // Auto-expire
                ]);
                
                // Update reserved quantity
                $product->increment('qty_reserved', $item['quantity']);
                
                // Ledger entry
                $this->recordMovement([
                    'product_id' => $product->product_id,
                    'variant_id' => $product->id,
                    'warehouse_id' => $item['warehouse_id'],
                    'movement_type' => 'reservation',
                    'reference_type' => $referenceType,
                    'reference_id' => $referenceId,
                    'quantity' => 0, // No physical movement
                    'unit_cost' => $product->average_cost,
                    'qty_before' => $product->qty_on_hand,
                    'qty_after' => $product->qty_on_hand,
                ]);
            }
        });
    }
    
    public function release(int $referenceId, string $referenceType): void
    {
        DB::transaction(function () use ($referenceId, $referenceType) {
            $reservations = StockReservation::where([
                'reference_id' => $referenceId,
                'reference_type' => $referenceType,
                'status' => 'active',
            ])->get();
            
            foreach ($reservations as $reservation) {
                $product = ProductVariant::lockForUpdate()->find($reservation->product_variant_id);
                $product->decrement('qty_reserved', $reservation->quantity);
                $reservation->update(['status' => 'released']);
            }
        });
    }
    
    public function commit(int $referenceId, string $referenceType): void
    {
        DB::transaction(function () use ($referenceId, $referenceType) {
            $reservations = StockReservation::where([
                'reference_id' => $referenceId,
                'reference_type' => $referenceType,
                'status' => 'active',
            ])->get();
            
            foreach ($reservations as $reservation) {
                $product = ProductVariant::lockForUpdate()->find($reservation->product_variant_id);
                
                // Move from reserved to sold
                $product->decrement('qty_reserved', $reservation->quantity);
                $product->decrement('qty_on_hand', $reservation->quantity);
                $reservation->update(['status' => 'committed']);
                
                // Ledger entry
                $this->recordMovement([
                    'product_id' => $product->product_id,
                    'variant_id' => $product->id,
                    'warehouse_id' => $reservation->warehouse_id,
                    'movement_type' => 'sale',
                    'reference_type' => $referenceType,
                    'reference_id' => $referenceId,
                    'quantity' => -$reservation->quantity,
                    'unit_cost' => $product->average_cost,
                    'qty_before' => $product->qty_on_hand + $reservation->quantity,
                    'qty_after' => $product->qty_on_hand,
                ]);
            }
        });
    }
}
```

### Reservation Table
```sql
CREATE TABLE stock_reservations (
    id BIGSERIAL PRIMARY KEY,
    reference_type VARCHAR(50) NOT NULL,
    reference_id BIGINT NOT NULL,
    product_variant_id BIGINT NOT NULL REFERENCES product_variants(id),
    warehouse_id BIGINT NOT NULL REFERENCES warehouses(id),
    quantity INT NOT NULL CHECK (quantity > 0),
    status VARCHAR(20) DEFAULT 'active', -- active, released, committed, expired
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    
    INDEX idx_reservations_reference (reference_type, reference_id),
    INDEX idx_reservations_product_warehouse (product_variant_id, warehouse_id),
    INDEX idx_reservations_status_expires (status, expires_at) WHERE status = 'active'
);
```

## Valuation Methods

### Weighted Average Cost (WAC)
```php
class WeightedAverageCostService
{
    public function recalculate(int $productId, int $warehouseId): void
    {
        DB::transaction(function () use ($productId, $warehouseId) {
            // Get all inbound movements
            $inbound = InventoryMovement::where([
                'product_id' => $productId,
                'warehouse_id' => $warehouseId,
            ])
            ->whereIn('movement_type', ['purchase', 'transfer_in', 'return', 'production'])
            ->where('quantity', '>', 0)
            ->orderBy('created_at')
            ->get();
            
            $totalQty = 0;
            $totalCost = 0;
            
            foreach ($inbound as $movement) {
                $totalQty += $movement->quantity;
                $totalCost += $movement->total_cost;
            }
            
            $avgCost = $totalQty > 0 ? $totalCost / $totalQty : 0;
            
            // Update product variant
            ProductVariant::where([
                'product_id' => $productId,
                'warehouse_id' => $warehouseId,
            ])->update([
                'average_cost' => $avgCost,
                'last_cost' => $inbound->last()?->unit_cost ?? 0,
            ]);
        });
    }
    
    // Real-time update on each inbound movement
    public function updateOnInbound(InventoryMovement $movement): void
    {
        $product = ProductVariant::lockForUpdate()
            ->where('product_id', $movement->product_id)
            ->where('warehouse_id', $movement->warehouse_id)
            ->first();
        
        $newQty = $product->qty_on_hand + $movement->quantity;
        $newCost = (($product->qty_on_hand * $product->average_cost) + $movement->total_cost) / $newQty;
        
        $product->update([
            'average_cost' => $newCost,
            'last_cost' => $movement->unit_cost,
        ]);
    }
}
```

### FIFO/LIFO Cost Layers
```php
class FifoCostService
{
    public function consumeFifo(int $productId, int $warehouseId, int $quantity): array
    {
        $layers = CostLayer::where([
            'product_id' => $productId,
            'warehouse_id' => $warehouseId,
        ])
        ->where('remaining_qty', '>', 0)
        ->orderBy('created_at') // FIFO: oldest first
        ->lockForUpdate()
        ->get();
        
        $consumed = [];
        $remaining = $quantity;
        
        foreach ($layers as $layer) {
            $take = min($layer->remaining_qty, $remaining);
            
            $layer->decrement('remaining_qty', $take);
            $consumed[] = [
                'layer_id' => $layer->id,
                'quantity' => $take,
                'unit_cost' => $layer->unit_cost,
                'total_cost' => $take * $layer->unit_cost,
            ];
            
            $remaining -= $take;
            if ($remaining <= 0) break;
        }
        
        if ($remaining > 0) {
            throw new InsufficientStockException();
        }
        
        return $consumed;
    }
}
```

### Cost Layer Table
```sql
CREATE TABLE cost_layers (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL,
    variant_id BIGINT,
    warehouse_id BIGINT NOT NULL,
    unit_cost DECIMAL(15,4) NOT NULL,
    original_qty INT NOT NULL,
    remaining_qty INT NOT NULL,
    reference_type VARCHAR(50), -- purchase, transfer, production
    reference_id BIGINT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    
    INDEX idx_layers_product_warehouse (product_id, warehouse_id, remaining_qty)
);
```

## Stock Adjustments

### Adjustment Types
```php
enum AdjustmentType: string
{
    case CYCLE_COUNT = 'cycle_count';        // Scheduled count
    case PHYSICAL_COUNT = 'physical_count';  // Full inventory
    case DAMAGE = 'damage';                  // Damaged goods
    case THEFT = 'theft';                    // Loss/theft
    case EXPIRY = 'expiry';                  // Expired goods
    case WRITE_OFF = 'write_off';            // Obsolete
    case RECEIVING = 'receiving';            // Receiving correction
    case FOUND = 'found';                    // Unrecorded stock found
}

class StockAdjustmentService
{
    public function adjust(AdjustmentDTO $dto): StockAdjustment
    {
        return DB::transaction(function () use ($dto) {
            $product = ProductVariant::lockForUpdate()
                ->where('id', $dto->variantId)
                ->where('warehouse_id', $dto->warehouseId)
                ->firstOrFail();
            
            $qtyBefore = $product->qty_on_hand;
            $qtyAfter = $qtyBefore + $dto->quantityChange;
            
            if ($qtyAfter < 0) {
                throw new \InvalidArgumentException('Adjustment would result in negative stock');
            }
            
            $product->update(['qty_on_hand' => $qtyAfter]);
            
            // Create adjustment record
            $adjustment = StockAdjustment::create([
                'adjustment_type' => $dto->type->value,
                'product_variant_id' => $product->id,
                'warehouse_id' => $dto->warehouseId,
                'qty_before' => $qtyBefore,
                'qty_after' => $qtyAfter,
                'quantity_change' => $dto->quantityChange,
                'unit_cost' => $product->average_cost,
                'total_value_change' => $dto->quantityChange * $product->average_cost,
                'reason' => $dto->reason,
                'reference_number' => $dto->referenceNumber,
                'approved_by' => auth()->id(),
                'approved_at' => now(),
            ]);
            
            // Ledger entry
            $this->recordMovement([
                'product_id' => $product->product_id,
                'variant_id' => $product->id,
                'warehouse_id' => $dto->warehouseId,
                'movement_type' => 'adjustment',
                'reference_type' => 'stock_adjustment',
                'reference_id' => $adjustment->id,
                'quantity' => $dto->quantityChange,
                'unit_cost' => $product->average_cost,
                'qty_before' => $qtyBefore,
                'qty_after' => $qtyAfter,
            ]);
            
            return $adjustment;
        });
    }
}
```

## Multi-Warehouse

### Transfer Between Warehouses
```php
class WarehouseTransferService
{
    public function createTransfer(TransferDTO $dto): Transfer
    {
        return DB::transaction(function () use ($dto) {
            // Validate source stock
            foreach ($dto->items as $item) {
                $source = ProductVariant::lockForUpdate()
                    ->where('product_id', $item->productId)
                    ->where('warehouse_id', $dto->fromWarehouseId)
                    ->firstOrFail();
                
                $available = $source->qty_on_hand - $source->qty_reserved;
                if ($available < $item->quantity) {
                    throw new InsufficientStockException();
                }
            }
            
            $transfer = Transfer::create([
                'from_warehouse_id' => $dto->fromWarehouseId,
                'to_warehouse_id' => $dto->toWarehouseId,
                'status' => 'pending',
                'requested_by' => auth()->id(),
            ]);
            
            foreach ($dto->items as $item) {
                TransferItem::create([
                    'transfer_id' => $transfer->id,
                    'product_id' => $item->productId,
                    'variant_id' => $item->variantId,
                    'quantity' => $item->quantity,
                ]);
                
                // Reserve at source
                $this->reservationService->reserve('transfer', $transfer->id, [[
                    'variant_id' => $item->variantId,
                    'warehouse_id' => $dto->fromWarehouseId,
                    'quantity' => $item->quantity,
                ]]);
            }
            
            return $transfer;
        });
    }
    
    public function ship(Transfer $transfer): void
    {
        DB::transaction(function () use ($transfer) {
            foreach ($transfer->items as $item) {
                // Release reservation, decrement source
                $source = ProductVariant::lockForUpdate()
                    ->where('product_id', $item->product_id)
                    ->where('warehouse_id', $transfer->from_warehouse_id)
                    ->first();
                
                $source->decrement('qty_reserved', $item->quantity);
                $source->decrement('qty_on_hand', $item->quantity);
                
                // Ledger: outbound from source
                $this->recordMovement([
                    'product_id' => $item->product_id,
                    'variant_id' => $item->variant_id,
                    'warehouse_id' => $transfer->from_warehouse_id,
                    'movement_type' => 'transfer_out',
                    'reference_type' => 'transfer',
                    'reference_id' => $transfer->id,
                    'quantity' => -$item->quantity,
                    'unit_cost' => $source->average_cost,
                    'qty_before' => $source->qty_on_hand + $item->quantity,
                    'qty_after' => $source->qty_on_hand,
                ]);
            }
            
            $transfer->update(['status' => 'in_transit', 'shipped_at' => now()]);
        });
    }
    
    public function receive(Transfer $transfer, array $receivedQuantities): void
    {
        DB::transaction(function () use ($transfer, $receivedQuantities) {
            foreach ($transfer->items as $item) {
                $received = $receivedQuantities[$item->id] ?? $item->quantity;
                
                // Add to destination
                $dest = ProductVariant::lockForUpdate()
                    ->where('product_id', $item->product_id)
                    ->where('warehouse_id', $transfer->to_warehouse_id)
                    ->firstOrFail();
                
                $dest->increment('qty_on_hand', $received);
                
                // Ledger: inbound to destination
                $this->recordMovement([
                    'product_id' => $item->product_id,
                    'variant_id' => $item->variant_id,
                    'warehouse_id' => $transfer->to_warehouse_id,
                    'movement_type' => 'transfer_in',
                    'reference_type' => 'transfer',
                    'reference_id' => $transfer->id,
                    'quantity' => $received,
                    'unit_cost' => $item->unit_cost, // Transfer at cost
                    'qty_before' => $dest->qty_on_hand - $received,
                    'qty_after' => $dest->qty_on_hand,
                ]);
                
                // Handle discrepancies
                if ($received < $item->quantity) {
                    $this->recordDiscrepancy($transfer, $item, $received);
                }
            }
            
            $transfer->update(['status' => 'completed', 'received_at' => now()]);
        });
    }
}
```

## Reporting & Analytics

### Stock Position Query
```sql
-- Current stock position with valuation
SELECT 
    p.id, p.sku, p.name,
    w.code as warehouse,
    pv.qty_on_hand,
    pv.qty_reserved,
    (pv.qty_on_hand - pv.qty_reserved) as qty_available,
    pv.average_cost,
    (pv.qty_on_hand * pv.average_cost) as total_value
FROM product_variants pv
JOIN products p ON pv.product_id = p.id
JOIN warehouses w ON pv.warehouse_id = w.id
WHERE pv.qty_on_hand > 0
ORDER BY p.sku, w.code;
```

### Movement History
```sql
-- Stock card for single product
SELECT 
    im.created_at,
    im.movement_type,
    im.reference_type,
    im.reference_id,
    im.quantity,
    im.unit_cost,
    im.qty_after as running_balance,
    im.batch_number,
    im.expiry_date
FROM inventory_movements im
WHERE im.product_id = 123 AND im.warehouse_id = 1
ORDER BY im.created_at, im.id;
```

## Testing

```php
it('reserves stock and prevents overselling', function () {
    $product = ProductVariant::factory()->create([
        'qty_on_hand' => 10,
        'qty_reserved' => 0,
    ]);
    
    // Reserve 5
    $service->reserve('order', 1, [[
        'variant_id' => $product->id,
        'warehouse_id' => $product->warehouse_id,
        'quantity' => 5,
    ]]);
    
    $product->refresh();
    expect($product->qty_reserved)->toBe(5);
    expect($product->qty_on_hand)->toBe(10);
    
    // Try to reserve 6 more (should fail)
    expect(fn () => $service->reserve('order', 2, [[
        'variant_id' => $product->id,
        'warehouse_id' => $product->warehouse_id,
        'quantity' => 6,
    ]]))->toThrow(InsufficientStockException::class);
});

it('commits reservation and reduces on-hand', function () {
    $product = ProductVariant::factory()->create(['qty_on_hand' => 10, 'qty_reserved' => 5]);
    
    $service->commit(1, 'order');
    
    $product->refresh();
    expect($product->qty_on_hand)->toBe(5);
    expect($product->qty_reserved)->toBe(0);
});
```