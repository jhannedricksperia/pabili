---
name: mobile-first-design
description: Mobile-first responsive design patterns, touch optimization, and progressive enhancement strategies
---

# Mobile-First Design Skill

## Philosophy
Design for the smallest screen first, then progressively enhance for larger viewports. This ensures core functionality works everywhere and avoids "desktop-down" bloat.

## Breakpoint Strategy

### Minimal Breakpoints (3-4 tiers)
```css
:root {
  /* Mobile first — no media query needed */
  --bp-xs: 0;      /* 0-599px: Phone */
  --bp-sm: 600px;  /* 600-839px: Large phone / small tablet */
  --bp-md: 840px;  /* 840-1199px: Tablet */
  --bp-lg: 1200px; /* 1200-1599px: Desktop */
  --bp-xl: 1600px; /* 1600px+: Large desktop */
}

/* Usage: mobile-first (min-width) */
.container {
  padding: 16px;           /* Mobile */
}
@media (min-width: 600px) {
  .container { padding: 24px; }
}
@media (min-width: 840px) {
  .container { padding: 32px; max-width: 800px; margin: 0 auto; }
}
@media (min-width: 1200px) {
  .container { max-width: 1120px; }
}
```

### Container Queries (Modern Alternative)
```css
/* For component-level responsiveness */
.card-container {
  container-type: inline-size;
  container-name: card;
}

@container card (min-width: 400px) {
  .card { grid-template-columns: 1fr 1fr; }
}
@container card (min-width: 600px) {
  .card { grid-template-columns: 1fr 2fr; }
}
```

## Touch Optimization

### Tap Targets
```css
/* Minimum 48×48dp (Material) / 44×44pt (iOS) */
.touch-target {
  min-height: 48px;
  min-width: 48px;
  /* For inline elements, use padding */
  padding: 12px 16px;
}

/* Generous spacing between targets */
.touch-target + .touch-target {
  margin-left: 8px; /* or gap in flex/grid */
}

/* Full-width buttons on mobile */
@media (max-width: 599px) {
  .btn-mobile-full {
    width: 100%;
    justify-content: center;
  }
}
```

### Touch Gestures
```tsx
// Swipeable list item (react-swipeable or custom)
import { useSwipeable } from 'react-swipeable';

const SwipeableRow = ({ children, onDelete, onArchive }) => {
  const [offset, setOffset] = useState(0);
  const handlers = useSwipeable({
    onSwipedLeft: onDelete,
    onSwipedRight: onArchive,
    trackMouse: true,
    preventScrollOnSwipe: true,
  });
  
  return (
    <div {...handlers} style={{ transform: `translateX(${offset}px)` }}>
      <div className="flex-1 bg-surface">{children}</div>
      <div className="absolute left-0 top-0 bottom-0 w-20 bg-green-500 flex items-center justify-center px-4">
        Archive
      </div>
      <div className="absolute right-0 top-0 bottom-0 w-20 bg-red-500 flex items-center justify-center px-4">
        Delete
      </div>
    </div>
  );
};

// Pull-to-refresh
const PullToRefresh = ({ onRefresh, children }) => {
  const [pullDistance, setPullDistance] = useState(0);
  const [refreshing, setRefreshing] = useState(false);
  
  const handleTouchStart = (e: TouchEvent) => {
    if (window.scrollY > 0) return;
    startY = e.touches[0].clientY;
  };
  
  const handleTouchMove = (e: TouchEvent) => {
    if (window.scrollY > 0) return;
    const distance = e.touches[0].clientY - startY;
    if (distance > 0) {
      e.preventDefault();
      setPullDistance(Math.min(distance * 0.5, 80));
    }
  };
  
  const handleTouchEnd = async () => {
    if (pullDistance > 60) {
      setRefreshing(true);
      await onRefresh();
    }
    setPullDistance(0);
    setRefreshing(false);
  };
  
  return (
    <div
      onTouchStart={handleTouchStart}
      onTouchMove={handleTouchMove}
      onTouchEnd={handleTouchEnd}
      style={{ transform: `translateY(${pullDistance}px)` }}
    >
      {refreshing && <Spinner className="mx-auto my-4" />}
      {children}
    </div>
  );
};
```

### Virtual Keyboard Handling
```css
/* Prevent layout shift on keyboard open */
.visual-viewport-fix {
  /* Use visual viewport API for fixed elements */
}

/* Input focus scroll behavior */
input, textarea, select {
  font-size: 16px; /* Prevents zoom on iOS */
}

/* Safe area insets for notches */
:root {
  --safe-top: env(safe-area-inset-top, 0px);
  --safe-right: env(safe-area-inset-right, 0px);
  --safe-bottom: env(safe-area-inset-bottom, 0px);
  --safe-left: env(safe-area-inset-left, 0px);
}

.fixed-bottom-bar {
  position: fixed;
  bottom: 0;
  left: 0;
  right: 0;
  padding-bottom: calc(16px + var(--safe-bottom));
}
```

## Progressive Enhancement

### Core Experience (No JS)
```html
<!-- Works without JavaScript -->
<form action="/submit" method="POST">
  <label for="email">Email</label>
  <input type="email" id="email" name="email" required>
  <button type="submit">Submit</button>
</form>

<!-- Enhanced with JS -->
<script>
  // Intercept form, show inline validation, submit via fetch
  document.querySelector('form').addEventListener('submit', async (e) => {
    e.preventDefault();
    // Enhanced UX: inline errors, loading state, toast success
  });
</script>
```

### Feature Detection
```tsx
// Use @supports in CSS, feature detection in JS
const supportsContainerQueries = CSS.supports('container-type', 'inline-size');
const supportsViewTransitions = 'startViewTransition' in document;
const supportsAnchorPositioning = 'anchor' in document.createElement('div').style;

// Progressive image loading
<picture>
  <source type="image/avif" srcSet="image.avif" />
  <source type="image/webp" srcSet="image.webp" />
  <img src="image.jpg" alt="" loading="lazy" decoding="async" />
</picture>
```

### Network-Aware Loading
```tsx
// Use Network Information API
const useNetworkStatus = () => {
  const [connection, setConnection] = useState<NetworkInformation | null>(null);
  
  useEffect(() => {
    if ('connection' in navigator) {
      const conn = (navigator as any).connection;
      setConnection(conn);
      const handler = () => setConnection(conn);
      conn.addEventListener('change', handler);
      return () => conn.removeEventListener('change', handler);
    }
  }, []);
  
  return connection;
};

// Adaptive image quality
const AdaptiveImage = ({ src, alt }) => {
  const connection = useNetworkStatus();
  const saveData = connection?.saveData || connection?.effectiveType === 'slow-2g' || connection?.effectiveType === '2g';
  
  return (
    <picture>
      <source srcSet={`${src}?q=${saveData ? 30 : 75}&fm=webp`} type="image/webp" />
      <img src={`${src}?q=${saveData ? 30 : 75}`} alt={alt} loading="lazy" />
    </picture>
  );
};
```

## Layout Patterns

### Mobile-First Navigation
```tsx
// Bottom Navigation Bar (Primary on mobile)
const BottomNav = ({ items, selected, onSelect }) => (
  <nav 
    className="fixed bottom-0 left-0 right-0 z-50 
      bg-surface border-t border-outline-variant
      shadow-lg safe-area-inset-bottom"
    role="navigation"
    aria-label="Main"
  >
    <div className="flex justify-around max-w-2xl mx-auto">
      {items.map((item, i) => (
        <button
          key={item.id}
          onClick={() => onSelect(i)}
          className={cn(
            'flex flex-col items-center gap-1 px-3 py-2',
            'rounded-full min-w-[72px]',
            'transition-colors duration-200',
            i === selected 
              ? 'text-primary bg-primary-container' 
              : 'text-on-surface-variant'
          )}
          aria-current={i === selected ? 'page' : undefined}
          aria-label={item.label}
        >
          <item.icon className="size-6" aria-hidden="true" />
          <span className="text-xs font-medium">{item.label}</span>
        </button>
      ))}
    </div>
  </nav>
);

// Hamburger → Drawer on mobile, Rail on tablet
const ResponsiveNav = ({ items, selected, onSelect }) => {
  const [drawerOpen, setDrawerOpen] = useState(false);
  const isTablet = useMediaQuery('(min-width: 600px)');
  const isDesktop = useMediaQuery('(min-width: 840px)');
  
  if (isDesktop) return <NavigationRail items={items} selected={selected} onSelect={onSelect} />;
  
  return (
    <>
      {!isTablet && (
        <button
          className="p-2 rounded-lg text-on-surface hover:bg-surface-container"
          onClick={() => setDrawerOpen(true)}
          aria-label="Open menu"
          aria-expanded={drawerOpen}
        >
          <MenuIcon className="size-6" />
        </button>
      )}
      <Drawer open={drawerOpen} onClose={() => setDrawerOpen(false)}>
        <NavigationDrawer items={items} selected={selected} onSelect={onSelect} />
      </Drawer>
      {isTablet && !isDesktop && (
        <NavigationRail items={items} selected={selected} onSelect={onSelect} collapsed />
      )}
    </>
  );
};
```

### Responsive Grid Systems
```css
/* Auto-fit grid — no media queries needed */
.grid-auto {
  display: grid;
  gap: 16px;
  grid-template-columns: repeat(auto-fill, minmax(280px, 1fr));
}

/* Content-aware grids */
.card-grid {
  display: grid;
  gap: 16px;
  grid-template-columns: 1fr;
}

@media (min-width: 600px) {
  .card-grid { grid-template-columns: repeat(2, 1fr); }
}
@media (min-width: 840px) {
  .card-grid { grid-template-columns: repeat(3, 1fr); }
}
@media (min-width: 1200px) {
  .card-grid { grid-template-columns: repeat(4, 1fr); }
}

/* Sidebar layout */
.layout-sidebar {
  display: grid;
  gap: 24px;
  grid-template-columns: 1fr;
}

@media (min-width: 840px) {
  .layout-sidebar {
    grid-template-columns: 280px 1fr;
    align-items: start;
  }
}
```

### Fluid Typography
```css
/* Clamp-based fluid type — scales smoothly between breakpoints */
:root {
  --text-display: clamp(2rem, 5vw + 1rem, 4rem);
  --text-h1: clamp(1.75rem, 4vw + 1rem, 3rem);
  --text-h2: clamp(1.5rem, 3vw + 1rem, 2.25rem);
  --text-h3: clamp(1.25rem, 2vw + 1rem, 1.75rem);
  --text-body: clamp(1rem, 1vw + 0.5rem, 1.125rem);
  --text-small: clamp(0.875rem, 0.5vw + 0.75rem, 1rem);
}

/* Fluid spacing */
:root {
  --space-xs: clamp(4px, 1vw, 8px);
  --space-sm: clamp(8px, 2vw, 12px);
  --space-md: clamp(16px, 3vw, 24px);
  --space-lg: clamp(24px, 4vw, 32px);
  --space-xl: clamp(32px, 5vw, 48px);
}
```

## Performance on Mobile

### Critical CSS Inlining
```html
<head>
  <style>
    /* Inline critical styles for above-the-fold */
    .header, .hero, .nav { ... }
  </style>
  <link rel="preload" href="/styles.css" as="style" onload="this.onload=null;this.rel='stylesheet'">
  <noscript><link rel="stylesheet" href="/styles.css"></noscript>
</head>
```

### Image Optimization
```tsx
const OptimizedImage = ({ src, alt, widths = [320, 640, 960, 1280], sizes }) => (
  <picture>
    <source
      type="image/avif"
      srcSet={widths.map(w => `${src}?w=${w}&fm=avif ${w}w`).join(', ')}
      sizes={sizes}
    />
    <source
      type="image/webp"
      srcSet={widths.map(w => `${src}?w=${w}&fm=webp ${w}w`).join(', ')}
      sizes={sizes}
    />
    <img
      src={`${src}?w=${widths[1]}&fm=jpg`}
      srcSet={widths.map(w => `${src}?w=${w}&fm=jpg ${w}w`).join(', ')}
      sizes={sizes}
      alt={alt}
      loading="lazy"
      decoding="async"
      className="w-full h-auto"
    />
  </picture>
);
```

### Bundle Splitting by Route
```tsx
// Lazy load non-critical routes
const MobileSettings = lazy(() => import('./Settings'));
const MobileProfile = lazy(() => import('./Profile'));

// Preload on hover/focus
<Link
  to="/settings"
  onMouseEnter={() => import('./Settings')}
  onFocus={() => import('./Settings')}
>
  Settings
</Link>
```

## Testing Checklist

### Device Testing Matrix
| Category | Devices | Key Checks |
|----------|---------|------------|
| **Small Phone** | iPhone SE (375px), Galaxy S21 (360px) | Tap targets, text readability, horizontal scroll |
| **Large Phone** | iPhone 15 Pro (393px), Pixel 8 (412px) | Safe areas, keyboard handling |
| **Tablet Portrait** | iPad (768px), Galaxy Tab (800px) | Two-column layouts, navigation rail |
| **Tablet Landscape** | iPad (1024px) | Sidebar layouts, hover states |
| **Foldable** | Galaxy Z Fold (653px/840px) | Span/fold states, posture changes |

### Automated Testing
```ts
// playwright mobile testing
test.use({
  viewport: { width: 375, height: 667 },
  userAgent: 'iPhone...',
  hasTouch: true,
  isMobile: true,
});

test('tap targets meet 48px minimum', async ({ page }) => {
  await page.goto('/');
  const buttons = page.locator('button, a, [role="button"]');
  const count = await buttons.count();
  
  for (let i = 0; i < count; i++) {
    const box = await buttons.nth(i).boundingBox();
    expect(box?.width).toBeGreaterThanOrEqual(48);
    expect(box?.height).toBeGreaterThanOrEqual(48);
  }
});

test('no horizontal overflow', async ({ page }) => {
  await page.goto('/');
  const width = await page.evaluate(() => document.documentElement.scrollWidth);
  expect(width).toBeLessThanOrEqual(375);
});
```

## PWA Considerations
```json
// manifest.json
{
  "name": "App Name",
  "short_name": "App",
  "display": "standalone",
  "orientation": "portrait-primary",
  "theme_color": "#6750a4",
  "background_color": "#fef7ff",
  "icons": [
    { "src": "/icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "any maskable" },
    { "src": "/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any maskable" }
  ],
  "shortcuts": [
    { "name": "New Order", "url": "/orders/new", "icons": [{ "src": "/shortcut-order.png", "sizes": "192x192" }] }
  ]
}
```

```tsx
// Service Worker registration
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('/sw.js').then(reg => {
    reg.addEventListener('updatefound', () => {
      // Show update toast
    });
  });
}
```