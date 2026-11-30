# PABILI - Flutter POS System
## Production-Ready Plan (4-6 Weeks)

### Tech Stack
- **Frontend**: Flutter 3.x (Dart 3.x)
- **State Management**: Riverpod 2.x (code generation)
- **Local DB**: Drift (SQLite) - type-safe, reactive
- **Backend**: Supabase (PostgreSQL + Realtime + Auth + Storage)
- **Architecture**: Clean Architecture + Feature-First
- **DI**: riverpod_generator + freezed
- **Navigation**: go_router
- **UI**: Material 3 + custom design system

---

### Phase 1: Foundation (Week 1)
- [ ] Project setup: Flutter, dependencies, CI/CD
- [ ] Supabase project + schema design
- [ ] Drift local database schema
- [ ] Riverpod providers + code generation setup
- [ ] GoRouter navigation + deep links
- [ ] Design system (tokens, components, theming)
- [ ] Error handling + logging framework

### Phase 2: Core Domain (Week 2)
- [ ] Auth (Supabase Email/Phone + PIN fallback)
- [ ] Product CRUD (local + remote sync)
- [ ] Category management
- [ ] Inventory tracking (stock levels, adjustments)
- [ ] Barcode scanning (camera + Bluetooth scanner)
- [ ] Offline queue + conflict resolution

### Phase 3: Sales Engine (Week 3)
- [ ] Cart state management
- [ ] Checkout flow (cash, card, digital wallet, split payments)
- [ ] Discounts (%, fixed, buy-X-get-Y, tiered)
- [ ] Tax calculation (configurable per region)
- [ ] Receipt generation (thermal printer + PDF/email)
- [ ] Refunds/voids

### Phase 4: Hardware & Sync (Week 4)
- [ ] Thermal printer (Bluetooth/USB/Network - ESC/POS)
- [ ] Barcode scanner (HID + camera fallback)
- [ ] Cash drawer (printer-driven)
- [ ] Customer display (secondary screen)
- [ ] Supabase Realtime sync (products, inventory, orders)
- [ ] Background sync service

### Phase 5: Advanced Features (Week 5)
- [ ] Customer management (profiles, loyalty, credit)
- [ ] Sales reports (daily, hourly, product, category, payment)
- [ ] Shift management (open/close, cash count, Z/X reports)
- [ ] Multi-register support
- [ ] User roles/permissions
- [ ] Settings (receipt template, tax, currency, language)

### Phase 6: Polish & Release (Week 6)
- [ ] E2E tests + integration tests
- [ ] Performance profiling
- [ ] App signing + Play Console setup
- [ ] Crashlytics + Analytics
- [ ] Documentation + onboarding
- [ ] Beta testing + feedback iteration

---

### Database Schema (Supabase + Drift)

```sql
-- Users/Staff
profiles: id, email, phone, name, role, pin_hash, avatar_url, created_at
roles: id, name, permissions (jsonb)

-- Products
categories: id, name, description, image_url, sort_order, is_active
products: id, sku, barcode, name, description, category_id, 
          price, cost_price, tax_rate, unit, track_stock,
          min_stock, image_url, is_active, created_at, updated_at
product_variants: id, product_id, name, sku, barcode, price, cost_price, stock

-- Inventory
stock_movements: id, product_id, variant_id, type (in/out/adjustment), 
                 quantity, reason, reference_id, user_id, created_at
stock_levels: product_id, variant_id, quantity, reserved, updated_at

-- Sales
orders: id, order_number, user_id, customer_id, status, subtotal,
        discount_total, tax_total, total, paid_amount, change_amount,
        payment_methods (jsonb), notes, synced_at, created_at
order_items: id, order_id, product_id, variant_id, quantity, 
             unit_price, discount, tax_rate, total, notes

-- Payments
payments: id, order_id, method, amount, reference, status, 
          terminal_data (jsonb), created_at

-- Customers
customers: id, code, name, phone, email, address, loyalty_points,
           credit_limit, balance, tier, metadata (jsonb), created_at
customer_transactions: id, customer_id, type, amount, balance_after,
                       reference_id, notes, created_at

-- Settings
settings: key, value (jsonb), description
registers: id, name, location_id, printer_id, display_id, is_active
shifts: id, register_id, user_id, opening_cash, closing_cash,
        expected_cash, status, opened_at, closed_at
```

---

### Project Structure

```
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/
│   ├── errors/
│   ├── logging/
│   ├── network/
│   ├── themes/
│   └── utils/
├── data/
│   ├── local/
│   │   ├── database/          # Drift database
│   │   ├── dao/               # Data Access Objects
│   │   └── prefs/             # SharedPreferences
│   ├── remote/
│   │   ├── supabase/          # Supabase client + models
│   │   └── api/               # REST endpoints
│   ├── repositories/          # Repository implementations
│   └── sync/                  # Offline sync engine
├── domain/
│   ├── entities/
│   ├── repositories/          # Repository interfaces
│   ├── usecases/
│   └── value_objects/
├── presentation/
│   ├── features/
│   │   ├── auth/
│   │   ├── dashboard/
│   │   ├── products/
│   │   ├── cart/
│   │   ├── checkout/
│   │   ├── inventory/
│   │   ├── customers/
│   │   ├── reports/
│   │   ├── settings/
│   │   └── hardware/
│   ├── shared/
│   │   ├── widgets/
│   │   ├── providers/
│   │   └── routes/
│   └── design_system/
│       ├── tokens/
│       ├── components/
│       └── themes/
└── di/                        # Dependency injection (Riverpod)
```

---

### Key Technical Decisions

| Area | Choice | Rationale |
|------|--------|-----------|
| State | Riverpod 2 + Code Gen | Compile-time safety, easy testing, no context needed |
| Local DB | Drift | Type-safe SQL, reactive streams, migrations |
| Sync | Custom + Supabase Realtime | Full control over conflict resolution |
| Auth | Supabase Auth + Local PIN | Fast offline unlock, cloud sync |
| Navigation | go_router | Declarative, deep links, nested nav |
| DI | Riverpod Providers | Built-in, scoped, testable |
| Serialization | freezed + json_serializable | Immutable, pattern matching |
| Hardware | flutter_bluetooth_serial + usb_serial | ESC/POS for thermal, HID for scanner |

---

### Offline-First Strategy

1. **Write Path**: All writes go to Drift first → added to sync queue → background sync to Supabase
2. **Read Path**: UI reads from Drift streams (reactive) → always fresh
3. **Conflict Resolution**: 
   - Last-write-wins for products/settings (server timestamp)
   - Merge for inventory (sum quantities)
   - Manual for orders (never auto-merge)
4. **Sync Queue**: Persistent, ordered, retry with exponential backoff
5. **Realtime**: Subscribe to changes → apply to local DB → UI updates automatically

---

### Hardware Integration Details

**Thermal Printer (ESC/POS)**
- Bluetooth: `flutter_bluetooth_serial`
- USB: `usb_serial` (Android USB Host)
- Network: Raw TCP socket (port 9100)
- Commands: Text, QR, barcode, cut, cash drawer kick

**Barcode Scanner**
- Camera: `mobile_scanner` (ML Kit)
- Bluetooth HID: Acts as keyboard → `RawKeyboardListener`
- USB HID: `usb_serial` + HID parser

**Cash Drawer**
- Printer-driven (CD kick command on pin 2/5)
- Direct USB/Serial (rare)

---

### Supabase Realtime Channels

```dart
// Products & Inventory
supabase.channel('products').onPostgresChanges(...)
supabase.channel('stock_levels').onPostgresChanges(...)

// Orders (for kitchen display / multi-register)
supabase.channel('orders').onPostgresChanges(...)

// Settings (live config updates)
supabase.channel('settings').onPostgresChanges(...)
```

---

### Acceptance Criteria (Production Ready)

- [ ] Works 100% offline for 7+ days
- [ ] Sync completes in <2s when online
- [ ] Prints receipt in <1s (thermal)
- [ ] Scans barcode in <500ms (camera) / instant (HID)
- [ ] Handles 10,000+ products smoothly
- [ ] Shift closeout balances to ±$0.01
- [ ] Crash-free rate > 99.9%
- [ ] App size < 50MB
- [ ] Cold start < 2s
- [ ] Passes accessibility audit (WCAG 2.1 AA)