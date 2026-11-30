---
name: material-design-3
description: Material Design 3 (Material You) implementation guidelines for consistent, accessible, and adaptive UIs
---

# Material Design 3 Skill

## Purpose
Implementation guide for Material Design 3 (Material You) — dynamic color, adaptive layouts, expressive components, and accessibility-first patterns.

## Core Concepts

### Dynamic Color (Material You)
- **Source color** → 5 tonal palettes (Primary, Secondary, Tertiary, Neutral, Neutral Variant)
- **Tones 0–100** map to specific roles (10=surface, 90=on-surface, 40=primary container, etc.)
- **User-generated** (wallpaper) or **brand-provided** seed color
- **CSS Custom Properties** for runtime theming

```css
/* Material 3 Color Scheme (Light) */
:root {
  --md-sys-color-primary: #6750a4;
  --md-sys-color-on-primary: #ffffff;
  --md-sys-color-primary-container: #eaddff;
  --md-sys-color-on-primary-container: #21005d;
  --md-sys-color-secondary: #625b71;
  --md-sys-color-on-secondary: #ffffff;
  --md-sys-color-secondary-container: #e8def8;
  --md-sys-color-on-secondary-container: #1d192b;
  --md-sys-color-tertiary: #7d5260;
  --md-sys-color-on-tertiary: #ffffff;
  --md-sys-color-tertiary-container: #ffd8e4;
  --md-sys-color-on-tertiary-container: #31111d;
  --md-sys-color-error: #b3261e;
  --md-sys-color-on-error: #ffffff;
  --md-sys-color-error-container: #f9dedc;
  --md-sys-color-on-error-container: #410e0b;
  --md-sys-color-background: #fef7ff;
  --md-sys-color-on-background: #1c1b1f;
  --md-sys-color-surface: #fef7ff;
  --md-sys-color-on-surface: #1c1b1f;
  --md-sys-color-surface-variant: #e7e0ec;
  --md-sys-color-on-surface-variant: #49454f;
  --md-sys-color-outline: #79747e;
  --md-sys-color-outline-variant: #cac4d0;
  --md-sys-color-shadow: #000000;
  --md-sys-color-scrim: #000000;
  --md-sys-color-inverse-surface: #313033;
  --md-sys-color-inverse-on-surface: #f4eff4;
  --md-sys-color-inverse-primary: #d0bcff;
}

/* Dark theme */
[data-theme="dark"] {
  --md-sys-color-primary: #d0bcff;
  --md-sys-color-on-primary: #381e72;
  --md-sys-color-primary-container: #4f378b;
  --md-sys-color-on-primary-container: #eaddff;
  --md-sys-color-secondary: #ccc2dc;
  --md-sys-color-on-secondary: #332d41;
  --md-sys-color-secondary-container: #4a4458;
  --md-sys-color-on-secondary-container: #e8def8;
  --md-sys-color-tertiary: #efb8c8;
  --md-sys-color-on-tertiary: #492536;
  --md-sys-color-tertiary-container: #633b48;
  --md-sys-color-on-tertiary-container: #ffd8e4;
  --md-sys-color-error: #f2b8b5;
  --md-sys-color-on-error: #601410;
  --md-sys-color-error-container: #8c1d18;
  --md-sys-color-on-error-container: #f9dedc;
  --md-sys-color-background: #1c1b1f;
  --md-sys-color-on-background: #e6e1e5;
  --md-sys-color-surface: #1c1b1f;
  --md-sys-color-on-surface: #e6e1e5;
  --md-sys-color-surface-variant: #49454f;
  --md-sys-color-on-surface-variant: #cac4d0;
  --md-sys-color-outline: #938f99;
  --md-sys-color-outline-variant: #49454f;
  --md-sys-color-shadow: #000000;
  --md-sys-color-scrim: #000000;
  --md-sys-color-inverse-surface: #e6e1e5;
  --md-sys-color-inverse-on-surface: #313033;
  --md-sys-color-inverse-primary: #6750a4;
}
```

### Typography Scale (Material 3)
```css
:root {
  /* Display */
  --md-sys-typescale-display-large-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-display-large-size: 57px;
  --md-sys-typescale-display-large-weight: 400;
  --md-sys-typescale-display-large-line-height: 64px;
  --md-sys-typescale-display-large-tracking: -0.25px;
  
  --md-sys-typescale-display-medium-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-display-medium-size: 45px;
  --md-sys-typescale-display-medium-weight: 400;
  --md-sys-typescale-display-medium-line-height: 52px;
  --md-sys-typescale-display-medium-tracking: 0;
  
  --md-sys-typescale-display-small-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-display-small-size: 36px;
  --md-sys-typescale-display-small-weight: 400;
  --md-sys-typescale-display-small-line-height: 44px;
  --md-sys-typescale-display-small-tracking: 0;
  
  /* Headline */
  --md-sys-typescale-headline-large-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-headline-large-size: 32px;
  --md-sys-typescale-headline-large-weight: 400;
  --md-sys-typescale-headline-large-line-height: 40px;
  --md-sys-typescale-headline-large-tracking: 0;
  
  --md-sys-typescale-headline-medium-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-headline-medium-size: 28px;
  --md-sys-typescale-headline-medium-weight: 400;
  --md-sys-typescale-headline-medium-line-height: 36px;
  --md-sys-typescale-headline-medium-tracking: 0;
  
  --md-sys-typescale-headline-small-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-headline-small-size: 24px;
  --md-sys-typescale-headline-small-weight: 400;
  --md-sys-typescale-headline-small-line-height: 32px;
  --md-sys-typescale-headline-small-tracking: 0;
  
  /* Title */
  --md-sys-typescale-title-large-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-title-large-size: 22px;
  --md-sys-typescale-title-large-weight: 500;
  --md-sys-typescale-title-large-line-height: 28px;
  --md-sys-typescale-title-large-tracking: 0;
  
  --md-sys-typescale-title-medium-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-title-medium-size: 16px;
  --md-sys-typescale-title-medium-weight: 500;
  --md-sys-typescale-title-medium-line-height: 24px;
  --md-sys-typescale-title-medium-tracking: 0.15px;
  
  --md-sys-typescale-title-small-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-title-small-size: 14px;
  --md-sys-typescale-title-small-weight: 500;
  --md-sys-typescale-title-small-line-height: 20px;
  --md-sys-typescale-title-small-tracking: 0.1px;
  
  /* Body */
  --md-sys-typescale-body-large-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-body-large-size: 16px;
  --md-sys-typescale-body-large-weight: 400;
  --md-sys-typescale-body-large-line-height: 24px;
  --md-sys-typescale-body-large-tracking: 0.5px;
  
  --md-sys-typescale-body-medium-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-body-medium-size: 14px;
  --md-sys-typescale-body-medium-weight: 400;
  --md-sys-typescale-body-medium-line-height: 20px;
  --md-sys-typescale-body-medium-tracking: 0.25px;
  
  --md-sys-typescale-body-small-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-body-small-size: 12px;
  --md-sys-typescale-body-small-weight: 400;
  --md-sys-typescale-body-small-line-height: 16px;
  --md-sys-typescale-body-small-tracking: 0.4px;
  
  /* Label */
  --md-sys-typescale-label-large-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-label-large-size: 14px;
  --md-sys-typescale-label-large-weight: 500;
  --md-sys-typescale-label-large-line-height: 20px;
  --md-sys-typescale-label-large-tracking: 0.1px;
  
  --md-sys-typescale-label-medium-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-label-medium-size: 12px;
  --md-sys-typescale-label-medium-weight: 500;
  --md-sys-typescale-label-medium-line-height: 16px;
  --md-sys-typescale-label-medium-tracking: 0.5px;
  
  --md-sys-typescale-label-small-font: "Roboto Flex", sans-serif;
  --md-sys-typescale-label-small-size: 11px;
  --md-sys-typescale-label-small-weight: 500;
  --md-sys-typescale-label-small-line-height: 16px;
  --md-sys-typescale-label-small-tracking: 0.5px;
}
```

### Shape System
```css
:root {
  --md-sys-shape-corner-none: 0px;
  --md-sys-shape-corner-extra-small: 4px;
  --md-sys-shape-corner-small: 8px;
  --md-sys-shape-corner-medium: 12px;
  --md-sys-shape-corner-large: 16px;
  --md-sys-shape-corner-extra-large: 24px;
  --md-sys-shape-corner-full: 9999px;
  
  /* Component-specific */
  --md-sys-shape-button: var(--md-sys-shape-corner-full);
  --md-sys-shape-card: var(--md-sys-shape-corner-large);
  --md-sys-shape-dialog: var(--md-sys-shape-corner-large);
  --md-sys-shape-bottom-sheet: var(--md-sys-shape-corner-large);
  --md-sys-shape-text-field: var(--md-sys-shape-corner-small);
  --md-sys-shape-chip: var(--md-sys-shape-corner-full);
  --md-sys-shape-menu: var(--md-sys-shape-corner-medium);
}
```

### Elevation (Shadows)
```css
:root {
  --md-sys-elevation-level0: 0px 0px 0px 0px var(--md-sys-color-shadow);
  --md-sys-elevation-level1: 0px 1px 2px 0px var(--md-sys-color-shadow), 0px 1px 3px 1px var(--md-sys-color-shadow);
  --md-sys-elevation-level2: 0px 1px 2px 0px var(--md-sys-color-shadow), 0px 2px 6px 2px var(--md-sys-color-shadow);
  --md-sys-elevation-level3: 0px 4px 8px 0px var(--md-sys-color-shadow), 0px 6px 12px 4px var(--md-sys-color-shadow);
  --md-sys-elevation-level4: 0px 6px 10px 0px var(--md-sys-color-shadow), 0px 8px 18px 6px var(--md-sys-color-shadow);
  --md-sys-elevation-level5: 0px 8px 14px 0px var(--md-sys-color-shadow), 0px 12px 24px 8px var(--md-sys-color-shadow);
}
```

### Motion (Easing & Duration)
```css
:root {
  --md-sys-motion-easing-standard: cubic-bezier(0.2, 0, 0, 1);
  --md-sys-motion-easing-emphasized: cubic-bezier(0.2, 0, 0, 1);
  --md-sys-motion-easing-decelerated: cubic-bezier(0, 0, 0.2, 1);
  --md-sys-motion-easing-accelerated: cubic-bezier(0.4, 0, 1, 1);
  
  --md-sys-motion-duration-short1: 50ms;
  --md-sys-motion-duration-short2: 100ms;
  --md-sys-motion-duration-short3: 150ms;
  --md-sys-motion-duration-short4: 200ms;
  --md-sys-motion-duration-medium1: 250ms;
  --md-sys-motion-duration-medium2: 300ms;
  --md-sys-motion-duration-medium3: 350ms;
  --md-sys-motion-duration-medium4: 400ms;
  --md-sys-motion-duration-long1: 450ms;
  --md-sys-motion-duration-long2: 500ms;
  --md-sys-motion-duration-long3: 550ms;
  --md-sys-motion-duration-long4: 600ms;
}
```

## Component Implementation

### Button Variants (M3)
```tsx
// Filled Button (Primary)
const FilledButton = ({ children, ...props }) => (
  <button
    className={cn(
      'inline-flex items-center justify-center gap-2',
      'rounded-full px-4 py-2.5',
      'text-label-large font-medium',
      'bg-primary text-on-primary',
      'hover:bg-primary/90 focus:bg-primary/80 active:bg-primary/70',
      'disabled:opacity-50 disabled:pointer-events-none',
      'transition-colors duration-100',
      'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2'
    )}
    {...props}
  >
    {children}
  </button>
);

// Filled Tonal Button (Secondary)
const FilledTonalButton = ({ children, ...props }) => (
  <button
    className={cn(
      'inline-flex items-center justify-center gap-2',
      'rounded-full px-4 py-2.5',
      'text-label-large font-medium',
      'bg-secondary-container text-on-secondary-container',
      'hover:bg-secondary-container/90 focus:bg-secondary-container/80 active:bg-secondary-container/70',
      'disabled:opacity-50 disabled:pointer-events-none',
      'transition-colors duration-100',
      'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2'
    )}
    {...props}
  >
    {children}
  </button>
);

// Outlined Button
const OutlinedButton = ({ children, ...props }) => (
  <button
    className={cn(
      'inline-flex items-center justify-center gap-2',
      'rounded-full px-4 py-2.5',
      'text-label-large font-medium',
      'bg-transparent text-primary border border-outline',
      'hover:bg-primary/10 focus:bg-primary/10 active:bg-primary/15',
      'disabled:opacity-50 disabled:pointer-events-none',
      'transition-colors duration-100',
      'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2'
    )}
    {...props}
  >
    {children}
  </button>
);

// Text Button
const TextButton = ({ children, ...props }) => (
  <button
    className={cn(
      'inline-flex items-center justify-center gap-2',
      'rounded-full px-4 py-2.5',
      'text-label-large font-medium',
      'bg-transparent text-primary',
      'hover:bg-primary/10 focus:bg-primary/10 active:bg-primary/15',
      'disabled:opacity-50 disabled:pointer-events-none',
      'transition-colors duration-100',
      'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2'
    )}
    {...props}
  >
    {children}
  </button>
);

// Elevated Button (Filled + Shadow)
const ElevatedButton = ({ children, ...props }) => (
  <button
    className={cn(
      'inline-flex items-center justify-center gap-2',
      'rounded-full px-4 py-2.5',
      'text-label-large font-medium',
      'bg-primary-container text-on-primary-container',
      'shadow-[var(--md-sys-elevation-level1)]',
      'hover:shadow-[var(--md-sys-elevation-level2)] active:shadow-[var(--md-sys-elevation-level1)]',
      'disabled:opacity-50 disabled:pointer-events-none disabled:shadow-none',
      'transition-all duration-100',
      'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2'
    )}
    {...props}
  >
    {children}
  </button>
);
```

### Text Field (Filled & Outlined)
```tsx
const TextField = ({
  label,
  value,
  onChange,
  error,
  helperText,
  required,
  disabled,
  type = 'text',
  ...props
}) => {
  const id = useId();
  const errorId = `${id}-error`;
  const helperId = `${id}-helper`;
  
  return (
    <div className="w-full">
      <label htmlFor={id} className="mb-1.5 block text-label-medium text-on-surface-variant">
        {label} {required && <span className="text-error" aria-hidden="true">*</span>}
      </label>
      <div className="relative">
        <input
          id={id}
          type={type}
          value={value}
          onChange={onChange}
          disabled={disabled}
          required={required}
          aria-invalid={!!error}
          aria-describedby={error ? errorId : helperText ? helperId : undefined}
          className={cn(
            'w-full px-4 py-3',
            'text-body-large text-on-surface',
            'bg-surface-container-highest',
            'rounded-small',
            'border border-outline',
            'placeholder:text-on-surface-variant',
            'hover:border-outline-variant',
            'focus:outline-none focus:border-primary focus:border-2',
            'disabled:opacity-50 disabled:pointer-events-none disabled:bg-surface-container',
            'transition-colors duration-100',
            error && 'border-error focus:border-error'
          )}
          {...props}
        />
        {error && (
          <p id={errorId} className="mt-1.5 text-body-small text-error" role="alert">
            {error}
          </p>
        )}
        {!error && helperText && (
          <p id={helperId} className="mt-1.5 text-body-small text-on-surface-variant">
            {helperText}
          </p>
        )}
      </div>
    </div>
  );
};
```

### Card Variants
```tsx
// Elevated Card
const ElevatedCard = ({ children, ...props }) => (
  <div
    className={cn(
      'rounded-large',
      'bg-surface-container-low',
      'shadow-[var(--md-sys-elevation-level1)]',
      'border border-outline-variant'
    )}
    {...props}
  >
    {children}
  </div>
);

// Filled Card
const FilledCard = ({ children, ...props }) => (
  <div
    className={cn(
      'rounded-large',
      'bg-surface-container-high',
      'border border-outline-variant'
    )}
    {...props}
  >
    {children}
  </div>
);

// Outlined Card
const OutlinedCard = ({ children, ...props }) => (
  <div
    className={cn(
      'rounded-large',
      'bg-transparent',
      'border-2 border-outline'
    )}
    {...props}
  >
    {children}
  </div>
);
```

### Navigation Components

#### Navigation Bar (Mobile)
```tsx
const NavigationBar = ({ items, selectedIndex, onSelect }) => (
  <nav
    className={cn(
      'fixed bottom-0 left-0 right-0 z-50',
      'bg-surface-container-low border-t border-outline-variant',
      'shadow-[var(--md-sys-elevation-level3)]',
      'px-4 pb-4 pt-2 safe-area-inset-bottom'
    )}
    role="navigation"
    aria-label="Main navigation"
  >
    <div className="flex items-center justify-around max-w-2xl mx-auto">
      {items.map((item, index) => (
        <button
          key={item.label}
          onClick={() => onSelect(index)}
          className={cn(
            'flex flex-col items-center gap-1',
            'px-3 py-2 rounded-full',
            'transition-all duration-200 ease-standard',
            index === selectedIndex
              ? 'bg-primary-container text-on-primary-container'
              : 'text-on-surface-variant hover:bg-surface-container-high'
          )}
          aria-current={index === selectedIndex ? 'page' : undefined}
          aria-label={item.label}
        >
          <item.icon className={cn(
            'size-6',
            index === selectedIndex ? 'fill-current' : ''
          )} aria-hidden="true" />
          <span className="text-label-small font-medium">{item.label}</span>
        </button>
      ))}
    </div>
  </nav>
);
```

#### Navigation Rail (Tablet/Desktop)
```tsx
const NavigationRail = ({ items, selectedIndex, onSelect, collapsed = false }) => (
  <nav
    className={cn(
      'fixed left-0 top-0 bottom-0 z-40',
      'bg-surface-container-low border-r border-outline-variant',
      'transition-width duration-200 ease-standard',
      collapsed ? 'w-16' : 'w-72'
    )}
    role="navigation"
    aria-label="Main navigation"
  >
    <div className="flex flex-col h-full">
      {/* Top items */}
      <div className="flex flex-col flex-1 overflow-y-auto py-4">
        {items.map((item, index) => (
          <button
            key={item.label}
            onClick={() => onSelect(index)}
            className={cn(
              'flex items-center gap-4 px-4 py-3',
              'rounded-full mx-2 -ml-2',
              'transition-all duration-200 ease-standard',
              index === selectedIndex
                ? 'bg-primary-container text-on-primary-container'
                : 'text-on-surface-variant hover:bg-surface-container-high',
              collapsed && 'justify-center px-0'
            )}
            aria-current={index === selectedIndex ? 'page' : undefined}
            aria-label={item.label}
          >
            <item.icon className="size-6" aria-hidden="true" />
            {!collapsed && <span className="text-label-large font-medium">{item.label}</span>}
          </button>
        ))}
      </div>
      
      {/* Bottom actions */}
      <div className="p-4 border-t border-outline-variant">
        {/* User profile, settings, etc. */}
      </div>
    </div>
  </nav>
);
```

### Bottom Sheet
```tsx
const BottomSheet = ({ open, onClose, children, title }) => {
  return (
    <>
      {open && (
        <div
          className="fixed inset-0 z-50 bg-scrim/60 backdrop-blur-sm"
          onClick={onClose}
          aria-hidden="true"
        />
      )}
      <div
        className={cn(
          'fixed bottom-0 left-0 right-0 z-50',
          'bg-surface-container-low rounded-t-large',
          'shadow-[var(--md-sys-elevation-level4)]',
          'max-h-[80vh] flex flex-col',
          'safe-area-inset-bottom',
          open ? 'animate-slide-up' : 'animate-slide-down'
        )}
        role="dialog"
        aria-modal="true"
        aria-labelledby={title ? 'bottom-sheet-title' : undefined}
      >
        {title && (
          <header className="flex items-center justify-between p-4 border-b border-outline-variant">
            <h2 id="bottom-sheet-title" className="text-headline-small text-on-surface">
              {title}
            </h2>
            <button
              onClick={onClose}
              className="p-2 rounded-full text-on-surface-variant hover:bg-surface-container-high transition-colors"
              aria-label="Close"
            >
              <CloseIcon className="size-6" />
            </button>
          </header>
        )}
        <div className="flex-1 overflow-y-auto p-4">
          {children}
        </div>
      </div>
    </>
  );
};
```

## Adaptive Layouts

### Breakpoints
```css
:root {
  --md-sys-breakpoint-xs: 0px;
  --md-sys-breakpoint-sm: 600px;
  --md-sys-breakpoint-md: 840px;
  --md-sys-breakpoint-lg: 1200px;
  --md-sys-breakpoint-xl: 1600px;
}
```

### Responsive Grid
```tsx
const ResponsiveGrid = ({ children, columns = { xs: 1, sm: 2, md: 3, lg: 4 } }) => (
  <div className={cn(
    'grid gap-4',
    'grid-cols-1',
    'sm:grid-cols-2',
    'md:grid-cols-3',
    'lg:grid-cols-4'
  )}>
    {children}
  </div>
);
```

### Canonical Layouts
- **List-Detail**: Navigation Rail (left) + Content (right) on ≥840dp
- **Feed**: Single column on <600dp, two-column on ≥600dp
- **Settings**: Grouped list with section headers

## Accessibility

### Focus Management
```tsx
// Trap focus in modals/dialogs
const useFocusTrap = (active: boolean) => {
  const containerRef = useRef<HTMLDivElement>(null);
  
  useEffect(() => {
    if (!active) return;
    const container = containerRef.current;
    if (!container) return;
    
    const focusableElements = container.querySelectorAll(
      'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
    );
    const firstElement = focusableElements[0] as HTMLElement;
    const lastElement = focusableElements[focusableElements.length - 1] as HTMLElement;
    
    firstElement?.focus();
    
    const handleTab = (e: KeyboardEvent) => {
      if (e.key !== 'Tab') return;
      if (e.shiftKey && document.activeElement === firstElement) {
        e.preventDefault();
        lastElement?.focus();
      } else if (!e.shiftKey && document.activeElement === lastElement) {
        e.preventDefault();
        firstElement?.focus();
      }
    };
    
    container.addEventListener('keydown', handleTab);
    return () => container.removeEventListener('keydown', handleTab);
  }, [active]);
  
  return containerRef;
};
```

### Semantic Color Usage
```tsx
// Never use brand colors for status
// ✅ Correct
<div className="bg-status-error-container text-status-on-error-container" />

// ❌ Wrong
<div className="bg-primary-container text-on-primary-container" /> // for error
```

## Integration with Design Tokens

### Token Mapping (Figma → Code)
| Figma Token | CSS Variable | Usage |
|-------------|--------------|-------|
| `color/primary/40` | `--md-sys-color-primary-container` | Filled button bg |
| `color/primary/90` | `--md-sys-color-on-primary-container` | Filled button text |
| `color/primary/10` | `--md-sys-color-primary` | FAB, active nav |
| `color/neutral/95` | `--md-sys-color-surface` | Card background |
| `color/neutral/10` | `--md-sys-color-on-surface` | Primary text |

## Testing

### Visual Regression
```ts
// button.visual.test.tsx
import { test, expect } from '@playwright/test';

test.describe('Button visual regression', () => {
  const variants = ['filled', 'filled-tonal', 'outlined', 'text', 'elevated'];
  const states = ['default', 'hover', 'focus', 'active', 'disabled'];
  
  variants.forEach(variant => {
    states.forEach(state => {
      test(`${variant} button - ${state}`, async ({ page }) => {
        await page.goto(`/story/components-button--${variant}`);
        const button = page.locator('button').first();
        
        if (state === 'hover') await button.hover();
        if (state === 'focus') await button.focus();
        if (state === 'active') await button.click({ delay: 100 });
        if (state === 'disabled') await button.evaluate(el => el.disabled = true);
        
        await expect(button).toHaveScreenshot(`button-${variant}-${state}.png`);
      });
    });
  });
});
```

### A11y Testing
```ts
// a11y.test.ts
import { test, expect } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';

test('Button passes accessibility', async ({ page }) => {
  await page.goto('/story/components-button--primary');
  const accessibilityScanResults = await new AxeBuilder({ page }).analyze();
  expect(accessibilityScanResults.violations).toEqual([]);
});
```

## Migration from M2

### Key Changes
| M2 | M3 |
|----|----|
| `primaryColor` | `colorScheme.primary` (dynamic) |
| `surface` | `colorScheme.surface` + `surfaceContainer*` |
| `onSurface` | `colorScheme.onSurface` + `onSurfaceVariant` |
| `shape.rounded` | `shape.cornerMedium` (8dp→12dp) |
| `ButtonTheme` | Variant props (filled/tonal/outlined/text/elevated) |
| `BottomNavigation` | `NavigationBar` with active indicator |
| `Drawer` | `NavigationRail` + `BottomSheet` |

## Resources
- [Material 3 Spec](https://m3.material.io/)
- [Material Theme Builder](https://material-foundation.github.io/material-theme-builder/)
- [Material Web Components](https://github.com/material-components/material-web)
- [Figma Material 3 Kit](https://www.figma.com/community/file/1035203688168086460)