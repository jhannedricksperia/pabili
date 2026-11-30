---
name: pos-ui-design
description: POS-specific UI/UX design patterns for retail and hospitality interfaces
---

# POS UI Design Skill

## Purpose
Design principles and patterns for Point of Sale interfaces — high-speed, error-resistant, accessible to staff of varying technical ability, optimized for touch and hardware integration (scanners, printers, cash drawers).

## Core Principles

### Speed First
- **Target**: Common actions (scan, add item, tender, complete) ≤ 2 taps/clicks
- **Keyboard shortcuts** for every frequent action (F-keys, numpad, Enter/Esc)
- **No modal dialogs** in the hot path — use inline states, toasts, or side panels
- **Optimistic UI** — reflect action immediately, reconcile async

### Touch-Optimized
- Minimum tap target: **48×48 dp** (material) / **44×44 pt** (iOS)
- Generous spacing between interactive elements (≥ 8dp)
- Swipe gestures for secondary actions (void, discount, notes)
- Large numeric keypad for quantities/prices

### Error Prevention
- **Confirm destructive actions** (void transaction, refund, delete item) with clear affordance
- **Undo** for last 3-5 actions (swipe-from-edge or dedicated key)
- **Visual validation** — red border + inline message, not toast-only
- **Scanner-friendly** — auto-focus search/barcode field, audible feedback

### Cognitive Load Reduction
- **Single-column flow** on mobile/tablet; two-panel (cart + catalog) on desktop
- **Progressive disclosure** — advanced features (splits, layaways, customer lookup) behind "More" or long-press
- **Consistent iconography** — use established POS symbols (🛒 cart, 💳 payment, ⌫ void, 🔍 search)
- **Status always visible** — transaction total, tax, item count, payment due

## Layout Patterns

### Mobile / Tablet (Portrait)
```
┌─────────────────────────────────────┐
│  Header: Store | User | Shift | ⚙️  │  56dp
├─────────────────────────────────────┤
│  Search / Barcode Input (sticky)    │  56dp
├─────────────────────────────────────┤
│                                     │
│     Product Grid / List             │  Flex (scroll)
│     (large cards, 2-col grid)       │
│                                     │
├─────────────────────────────────────┤
│  Cart Sidebar (swipe/drawer)        │  320dp max
│  ┌───────────────────────────────┐  │
│  │ Item          Qty   Price     │  │
│  │ ────────────────────────────  │  │
│  │ Subtotal: $XX.XX              │  │
│  │ Tax:       $X.XX              │  │
│  │ ────────────────────────────  │  │
│  │ TOTAL:    $XX.XX  [PAY]       │  │
│  └───────────────────────────────┘  │
└─────────────────────────────────────┘
```

### Desktop / Landscape Tablet
```
┌──────────────────────────┬────────────────────────────┐
│   Product Catalog        │        Cart / Transaction  │
│   (search, categories,   │   ┌────────────────────┐   │
│    featured, grid/list)  │   │ Line Items         │   │
│                          │   │ ─────────────────  │   │
│                          │   │ Subtotal / Tax     │   │
│                          │   │ ─────────────────  │   │
│                          │   │ TOTAL        [PAY] │   │
│                          │   └────────────────────┘   │
│                          │   [Void] [Hold] [Recall]   │
└──────────────────────────┴────────────────────────────┘
```

## Component Specifications

### Product Card (Touch)
- **Size**: 160×200dp minimum
- **Image**: 160×120dp, object-fit: cover, placeholder skeleton
- **Name**: 2 lines max, truncate with ellipsis
- **Price**: Large, prominent (24sp bold)
- **Stock badge**: Low stock (≤5) = amber pill; Out = red pill + disabled
- **Tap**: Add to cart; **Long-press**: Options (qty, discount, notes, variants)

### Cart Line Item
- **Height**: 64dp minimum
- **Leading**: Product image (48×48dp) or category icon
- **Content**: Name, variant, price/ea
- **Trailing**: Qty stepper (−/+), line total, void button (icon-only, 48dp hit area)
- **Swipe left**: Quick void; **Swipe right**: Quick discount/notes

### Payment Screen
- **Tender buttons**: Full-width, 64dp height, large icon + label
  - Cash (with quick amounts: $5, $10, $20, $50, $100, Custom)
  - Card (integrated terminal status indicator)
  - Digital wallet (Apple/Google Pay)
  - Gift card / Store credit
  - Split tender (adds another row)
- **Change due**: Large, high-contrast, animated count-up
- **Receipt options**: Print / Email / SMS / None (persisted preference)

## Hardware Integration

### Barcode Scanner
- Global keyboard listener (prefix/suffix configurable)
- Auto-focus search field on any screen
- Visual + haptic + auditory feedback on successful scan
- Duplicate scan detection (debounce 500ms per SKU)

### Receipt Printer
- **ESC/POS** commands via WebUSB, Bluetooth, or network (mDNS discovery)
- Template-based: header (logo, store info), body (items, totals), footer (policy, survey, loyalty)
- Print preview modal before commit
- Auto-reprint on failure (queue + retry)

### Cash Drawer
- Triggered by cash tender completion (printer kick-out command or direct USB/Serial)
- Status polling (open/closed sensor) — warn if left open >30s

### Customer Display (Pole/Secondary Screen)
- Mirror cart + totals (read-only)
- Promotional content when idle
- WebSocket sync with main POS

## Accessibility (WCAG 2.1 AA)
- **Contrast**: 4.5:1 text, 3:1 UI elements (high-contrast mode toggle)
- **Focus order**: Logical (search → catalog → cart → payment)
- **Screen reader**: Live region for cart updates, total changes, errors
- **Keyboard**: Every action reachable; F1=Help, F2=Search, F3=Cart, F4=Pay, F12=Void
- **Reduced motion**: Disable animations, instant transitions

## Theming
- **Light** (default): Clean, high contrast for bright environments
- **Dark**: For dim venues (bars, theaters) — reduces eye strain
- **High Contrast**: For accessibility / outdoor / bright sunlight
- **Brand accent**: Configurable per tenant; never used for semantic state (error=red, success=green, warning=amber)

## Performance
- **Initial load** < 2s (critical path: search, cart, pay)
- **Offline-first**: Service worker caches catalog, processes transactions locally, syncs when online
- **Virtualized lists** for catalog (>500 SKUs) and cart (>50 lines)
- **Image optimization**: WebP, responsive sizes, lazy-load below fold

## Testing Checklist
- [ ] 100+ item transaction scroll performance
- [ ] Rapid scan (10 items in 5s) no dropped scans
- [ ] Offline transaction → online sync integrity
- [ ] Printer failure → retry queue survives app restart
- [ ] Cash drawer open sensor accuracy
- [ ] Screen reader announces cart changes
- [ ] Keyboard-only complete transaction
- [ ] Touch targets meet 48dp minimum
- [ ] Color-blind safe (protanopia/deuteranopia simulation)