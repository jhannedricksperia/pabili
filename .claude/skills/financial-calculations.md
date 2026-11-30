---
name: financial-calculations
description: Financial calculation patterns - money handling, tax computation, rounding, currency conversion, and precision
---

# Financial Calculations Skill

## Purpose
Precise financial computation patterns avoiding floating-point errors, handling tax, discounts, rounding, and multi-currency.

## Money Representation

### Integer Cents (Recommended)
```php
// Store as integer cents (PHP: int, DB: BIGINT)
class Money
{
    public function __construct(
        public readonly int $amount,    // In minor units (cents)
        public readonly string $currency = 'PHP', // ISO 4217
    ) {}
    
    public static function fromFloat(float $amount, string $currency = 'PHP'): self
    {
        // Avoid floating point: use string conversion
        return new self((int) round($amount * 100), $currency);
    }
    
    public static function fromString(string $amount, string $currency = 'PHP'): self
    {
        // Parse "1,234.56" → 123456
        $clean = str_replace([',', ' '], '', $amount);
        $parts = explode('.', $clean);
        $major = (int) $parts[0];
        $minor = strlen($parts[1] ?? '') >= 2 
            ? (int) substr($parts[1], 0, 2)
            : (int) (($parts[1] ?? '0') . '0');
        return new self($major * 100 + ($major >= 0 ? $minor : -$minor), $currency);
    }
    
    public function toFloat(): float
    {
        return $this->amount / 100;
    }
    
    public function formatted(int $decimals = 2): string
    {
        return number_format($this->amount / 100, $decimals, '.', ',');
    }
    
    // Arithmetic
    public function add(self $other): self { $this->assertSameCurrency($other); return new self($this->amount + $other->amount, $this->currency); }
    public function subtract(self $other): self { $this->assertSameCurrency($other); return new self($this->amount - $other->amount, $this->currency); }
    public function multiply(float $factor): self { return new self((int) round($this->amount * $factor), $this->currency); }
    public function divide(float $divisor): self { return new self((int) round($this->amount / $divisor), $this->currency); }
    public function percentage(float $percent): self { return $this->multiply($percent / 100); }
    
    // Comparison
    public function gt(self $other): bool { $this->assertSameCurrency($other); return $this->amount > $other->amount; }
    public function gte(self $other): bool { return $this->gt($other) || $this->eq($other); }
    public function lt(self $other): bool { return !$this->gte($other); }
    public function eq(self $other): bool { $this->assertSameCurrency($other); return $this->amount === $other->amount; }
    
    // Allocation (split money proportionally)
    public function allocate(array $ratios): array
    {
        $totalRatio = array_sum($ratios);
        $results = [];
        $remainder = $this->amount;
        
        foreach ($ratios as $i => $ratio) {
            $share = (int) floor($this->amount * $ratio / $totalRatio);
            if ($i === array_key_last($ratios)) {
                $share = $remainder; // Last gets remainder
            }
            $results[] = new self($share, $this->currency);
            $remainder -= $share;
        }
        return $results;
    }
    
    private function assertSameCurrency(self $other): void
    {
        if ($this->currency !== $other->currency) {
            throw new \InvalidArgumentException("Currency mismatch: {$this->currency} vs {$other->currency}");
        }
    }
}
```

### Brick/Money Library (Production)
```php
// composer require brick/money
use Brick\Money\Money;
use Brick\Money\Currency;
use Brick\Math\RoundingMode;

$price = Money::of(Currency::PHP, '1500.00');
$tax = $price->multipliedBy('0.12', 2, RoundingMode::HALF_UP); // ₱180.00
$total = $price->plus($tax); // ₱1680.00

// Allocation
$allocated = $total->allocate([3, 2]); // [₱1008.00, ₱672.00]
```

## Tax Calculations

### VAT (Value Added Tax)
```php
class PhilippineTaxCalculator
{
    public const VAT_RATE = 0.12; // 12%
    public const VAT_EXEMPT_THRESHOLD = 3000000; // ₱3M annual
    
    public function calculateVat(Money $amount, bool $isVatExempt = false): Money
    {
        if ($isVatExempt) {
            return new Money(0, $amount->currency);
        }
        
        // VAT = amount * 12% / 1.12 (if amount is VAT-inclusive)
        // OR amount * 12% (if amount is VAT-exclusive)
        return $amount->multiply(self::VAT_RATE);
    }
    
    public function calculateVatInclusive(Money $vatInclusiveAmount, bool $isVatExempt = false): VatBreakdown
    {
        if ($isVatExempt) {
            return new VatBreakdown(
                netAmount: $vatInclusiveAmount,
                vatAmount: new Money(0, $vatInclusiveAmount->currency),
                grossAmount: $vatInclusiveAmount,
            );
        }
        
        // Net = Gross / 1.12
        $netAmount = $vatInclusiveAmount->divide(1.12);
        $vatAmount = $vatInclusiveAmount->subtract($netAmount);
        
        return new VatBreakdown(
            netAmount: $netAmount,
            vatAmount: $vatAmount,
            grossAmount: $vatInclusiveAmount,
        );
    }
    
    public function calculateVatExclusive(Money $netAmount): VatBreakdown
    {
        $vatAmount = $netAmount->multiply(self::VAT_RATE);
        $grossAmount = $netAmount->add($vatAmount);
        
        return new VatBreakdown(
            netAmount: $netAmount,
            vatAmount: $vatAmount,
            grossAmount: $grossAmount,
        );
    }
}

readonly class VatBreakdown
{
    public function __construct(
        public Money $netAmount,
        public Money $vatAmount,
        public Money $grossAmount,
    ) {}
}
```

### Withholding Tax
```php
class WithholdingTaxCalculator
{
    // Philippine withholding tax rates
    public const RATES = [
        'professional' => 0.10,      // 10% - professionals
        'contractor' => 0.02,        // 2% - contractors
        'rent' => 0.05,              // 5% - rent
        'royalty' => 0.20,           // 20% - royalties
        'dividend' => 0.10,          // 10% - dividends
    ];
    
    public function calculate(Money $grossAmount, string $incomeType): Money
    {
        $rate = self::RATES[$incomeType] ?? 0;
        return $grossAmount->multiply($rate);
    }
}
```

## Discount Calculations

### Discount Types
```php
enum DiscountType: string
{
    case PERCENTAGE = 'percentage';     // 10% off
    case FIXED_AMOUNT = 'fixed_amount'; // ₱50 off
    case BUY_X_GET_Y = 'buy_x_get_y';   // Buy 2 get 1 free
    case TIERED = 'tiered';             // 5% off >100, 10% off >500
    case VOLUME = 'volume';             // Tiered by quantity
}

class DiscountCalculator
{
    public function calculate(Money $subtotal, Discount $discount): Money
    {
        return match ($discount->type) {
            DiscountType::PERCENTAGE => $this->percentage($subtotal, $discount->value),
            DiscountType::FIXED_AMOUNT => $this->fixedAmount($subtotal, $discount->value),
            DiscountType::TIERED => $this->tiered($subtotal, $discount->tiers),
            DiscountType::VOLUME => $this->volume($subtotal, $discount->quantity, $discount->tiers),
            DiscountType::BUY_X_GET_Y => $this->buyXGetY($subtotal, $discount->buyQty, $discount->getQty),
            default => new Money(0, $subtotal->currency),
        };
    }
    
    private function percentage(Money $amount, float $percent): Money
    {
        $discount = $amount->multiply($percent / 100);
        return $discount->min($amount); // Can't exceed subtotal
    }
    
    private function fixedAmount(Money $subtotal, Money $discount): Money
    {
        return $discount->min($subtotal);
    }
    
    private function tiered(Money $subtotal, array $tiers): Money
    {
        // Tiers: [['threshold' => 100000, 'rate' => 5], ['threshold' => 500000, 'rate' => 10]]
        $applicable = array_filter($tiers, fn ($t) => $subtotal->gte(new Money($t['threshold'] * 100)));
        $bestTier = max($applicable ?? [], key: fn ($t) => $t['rate']);
        return $this->percentage($subtotal, $bestTier['rate'] ?? 0);
    }
    
    private function buyXGetY(Money $subtotal, int $buyQty, int $getQty): Money
    {
        // Requires line-item level calculation
        // This is simplified - real implementation needs item details
        $freeRatio = $getQty / ($buyQty + $getQty);
        return $subtotal->multiply($freeRatio);
    }
}
```

## Rounding

### Rounding Modes
```php
enum RoundingMode: string
{
    case HALF_UP = 'HALF_UP';           // 1.5 → 2, 1.4 → 1 (standard)
    case HALF_DOWN = 'HALF_DOWN';       // 1.5 → 1, 1.6 → 2
    case HALF_EVEN = 'HALF_EVEN';       // Banker's rounding: 1.5 → 2, 2.5 → 2
    case UP = 'UP';                     // Away from zero
    case DOWN = 'DOWN';                 // Toward zero (truncate)
    case CEILING = 'CEILING';           // Toward +∞
    case FLOOR = 'FLOOR';               // Toward -∞
}

class RoundingService
{
    public function round(Money $amount, int $decimals = 2, RoundingMode $mode = RoundingMode::HALF_UP): Money
    {
        $factor = 10 ** $decimals;
        $scaled = $amount->amount / 100 * $factor;
        
        $rounded = match ($mode) {
            RoundingMode::HALF_UP => round($scaled),
            RoundingMode::HALF_DOWN => round($scaled - 0.5) + 1, // Simplified
            RoundingMode::HALF_EVEN => $this->bankersRound($scaled),
            RoundingMode::UP => $scaled > 0 ? ceil($scaled) : floor($scaled),
            RoundingMode::DOWN => $scaled > 0 ? floor($scaled) : ceil($scaled),
            RoundingMode::CEILING => ceil($scaled),
            RoundingMode::FLOOR => floor($scaled),
        };
        
        return new Money((int) ($rounded * 100 / $factor), $amount->currency);
    }
    
    // Cash rounding (Philippines: nearest ₱1 or ₱5)
    public function cashRound(Money $amount, int $increment = 1): Money
    {
        $pesos = $amount->amount / 100;
        $rounded = round($pesos / $increment) * $increment;
        return Money::fromFloat($rounded, $amount->currency);
    }
    
    private function bankersRound(float $value): float
    {
        $fraction = $value - floor($value);
        if ($fraction === 0.5) {
            return floor($value) % 2 === 0 ? floor($value) : ceil($value);
        }
        return round($value);
    }
}
```

## Currency Conversion

### Exchange Rate Service
```php
class CurrencyService
{
    public function __construct(
        private ExchangeRateProvider $provider,
        private Cache $cache,
    ) {}
    
    public function convert(Money $amount, string $targetCurrency): Money
    {
        if ($amount->currency === $targetCurrency) return $amount;
        
        $rate = $this->getRate($amount->currency, $targetCurrency);
        $convertedAmount = (int) round($amount->amount * $rate);
        
        return new Money($convertedAmount, $targetCurrency);
    }
    
    private function getRate(string $from, string $to): float
    {
        $key = "fx:{$from}:{$to}";
        return $this->cache->remember($key, 3600, fn () => $this->provider->getRate($from, $to));
    }
    
    // Historical rate for reporting
    public function convertAt(Money $amount, string $targetCurrency, DateTime $date): Money
    {
        $rate = $this->provider->getHistoricalRate($amount->currency, $targetCurrency, $date);
        return new Money((int) round($amount->amount * $rate), $targetCurrency);
    }
}
```

## Invoice Calculations

### Complete Invoice Calculation
```php
class InvoiceCalculator
{
    public function __construct(
        private PhilippineTaxCalculator $tax,
        private DiscountCalculator $discounts,
        private RoundingService $rounding,
    ) {}
    
    public function calculate(InvoiceInput $input): InvoiceResult
    {
        $lineItems = [];
        $subtotal = new Money(0, $input->currency);
        $totalDiscount = new Money(0, $input->currency);
        
        foreach ($input->items as $item) {
            $lineSubtotal = new Money($item->unitPrice * $item->quantity, $input->currency);
            $lineDiscount = $this->discounts->calculate($lineSubtotal, $item->discount ?? new Discount(DiscountType::PERCENTAGE, 0));
            $lineNet = $lineSubtotal->subtract($lineDiscount);
            
            $lineItems[] = new InvoiceLineResult(
                item: $item,
                subtotal: $lineSubtotal,
                discount: $lineDiscount,
                netAmount: $lineNet,
            );
            
            $subtotal = $subtotal->add($lineSubtotal);
            $totalDiscount = $totalDiscount->add($lineDiscount);
        }
        
        $netAmount = $subtotal->subtract($totalDiscount);
        
        // Shipping
        $shipping = new Money($input->shippingAmount ?? 0, $input->currency);
        $taxableAmount = $netAmount->add($shipping);
        
        // Tax
        $vatBreakdown = $this->tax->calculateVatExclusive($taxableAmount);
        
        // Total
        $total = $vatBreakdown->grossAmount;
        
        // Cash rounding
        $roundedTotal = $this->rounding->cashRound($total);
        $roundingAdjustment = $roundedTotal->subtract($total);
        
        return new InvoiceResult(
            lines: $lineItems,
            subtotal: $subtotal,
            totalDiscount: $totalDiscount,
            netAmount: $netAmount,
            shipping: $shipping,
            vat: $vatBreakdown,
            total: $roundedTotal,
            roundingAdjustment: $roundingAdjustment,
        );
    }
}

readonly class InvoiceInput
{
    public function __construct(
        public string $currency = 'PHP',
        public array $items = [],
        public ?int $shippingAmount = null,
        public bool $isVatExempt = false,
    ) {}
}

readonly class InvoiceResult
{
    public function __construct(
        public array $lines,
        public Money $subtotal,
        public Money $totalDiscount,
        public Money $netAmount,
        public Money $shipping,
        public VatBreakdown $vat,
        public Money $total,
        public Money $roundingAdjustment,
    ) {}
}
```

## Testing

```php
it('calculates VAT correctly', function () {
    $calc = new PhilippineTaxCalculator();
    
    // VAT-exclusive
    $breakdown = $calc->calculateVatExclusive(Money::fromFloat(1000));
    expect($breakdown->netAmount->toFloat())->toBe(1000.00);
    expect($breakdown->vatAmount->toFloat())->toBe(120.00);
    expect($breakdown->grossAmount->toFloat())->toBe(1120.00);
    
    // VAT-inclusive
    $breakdown = $calc->calculateVatInclusive(Money::fromFloat(1120));
    expect($breakdown->netAmount->toFloat())->toBe(1000.00);
    expect($breakdown->vatAmount->toFloat())->toBe(120.00);
});

it('handles money allocation without loss', function () {
    $amount = Money::fromFloat(100.00);
    $parts = $amount->allocate([1, 1, 1]); // Split 3 ways
    
    $sum = array_reduce($parts, fn ($carry, $p) => $carry->add($p), new Money(0, 'PHP'));
    expect($sum->eq($amount))->toBeTrue();
});

it('cash rounds to nearest peso', function () {
    $rounding = new RoundingService();
    
    expect($rounding->cashRound(Money::fromFloat(100.49))->toFloat())->toBe(100);
    expect($rounding->cashRound(Money::fromFloat(100.50))->toFloat())->toBe(101);
    expect($rounding->cashRound(Money::fromFloat(100.51))->toFloat())->toBe(101);
});
```