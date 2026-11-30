---
name: accessibility-audit
description: WCAG 2.1/2.2 compliance auditing, automated testing, and remediation patterns for accessible web applications
---

# Accessibility Audit Skill

## Purpose
Systematic approach to auditing and fixing accessibility issues — WCAG 2.1 AA compliance, automated + manual testing, and sustainable remediation workflows.

## WCAG 2.1 AA Checklist

### Perceivable
- [ ] **1.1.1 Non-text Content**: All images have alt text; decorative images use `alt=""` or `role="presentation"`
- [ ] **1.2.1 Audio-only/Video-only**: Transcripts for audio, captions for video
- [ ] **1.2.2 Captions**: Live captions for live video
- [ ] **1.2.3 Audio Description**: Audio description for video
- [ ] **1.3.1 Info & Relationships**: Semantic HTML (headings, lists, tables, landmarks)
- [ ] **1.3.2 Meaningful Sequence**: DOM order matches visual order
- [ ] **1.3.3 Sensory Characteristics**: No reliance on shape/color/sound alone
- [ ] **1.3.4 Orientation**: Content works in portrait and landscape
- [ ] **1.3.5 Identify Input Purpose**: Autocomplete attributes on forms
- [ ] **1.4.1 Use of Color**: Color not sole indicator (add icons, patterns, text)
- [ ] **1.4.2 Audio Control**: Auto-playing audio has pause/stop/volume
- [ ] **1.4.3 Contrast (Minimum)**: 4.5:1 text, 3:1 large text (18pt+/14pt+ bold), 3:1 UI components
- [ ] **1.4.4 Resize Text**: 200% zoom without loss of function/content
- [ ] **1.4.5 Images of Text**: Use real text instead of images of text
- [ ] **1.4.10 Reflow**: 320px width without horizontal scroll (except 2D scrolling)
- [ ] **1.4.11 Non-text Contrast**: 3:1 for UI components, graphical objects
- [ ] **1.4.12 Text Spacing**: Line height 1.5x, paragraph 2x, letter 0.12x, word 0.16x
- [ ] **1.4.13 Content on Hover/Focus**: Dismissible, hoverable, persistent

### Operable
- [ ] **2.1.1 Keyboard**: All functionality via keyboard
- [ ] **2.1.2 No Keyboard Trap**: Focus can move away from all components
- [ ] **2.1.4 Character Key Shortcuts**: Disable/remap single-key shortcuts
- [ ] **2.2.1 Timing Adjustable**: Extend/turn off time limits
- [ ] **2.2.2 Pause, Stop, Hide**: Moving/blinking content controllable
- [ ] **2.3.1 Three Flashes**: No content flashes >3x/sec
- [ ] **2.4.1 Bypass Blocks**: Skip to main content link
- [ ] **2.4.2 Page Titled**: Descriptive `<title>`
- [ ] **2.4.3 Focus Order**: Logical tab order
- [ ] **2.4.4 Link Purpose**: Link text describes purpose (or aria-label)
- [ ] **2.4.5 Multiple Ways**: Search, sitemap, or table of contents
- [ ] **2.4.6 Headings & Labels**: Descriptive headings/labels
- [ ] **2.4.7 Focus Visible**: Visible focus indicator (3:1 contrast, 2px thickness)
- [ ] **2.5.1 Pointer Gestures**: Multi-point/path gestures have single-pointer alternative
- [ ] **2.5.2 Pointer Cancellation**: Up-event triggers action (not down)
- [ ] **2.5.3 Label in Name**: Accessible name includes visible label text
- [ ] **2.5.4 Motion Actuation**: Motion-triggered functions have alternative
- [ ] **2.5.5 Target Size**: 44×44 CSS pixels minimum (AAA: 48×48)
- [ ] **2.5.6 Concurrent Input Mechanisms**: Don't disable platform inputs

### Understandable
- [ ] **3.1.1 Language of Page**: `lang` attribute on `<html>`
- [ ] **3.1.2 Language of Parts**: `lang` on foreign language sections
- [ ] **3.2.1 On Focus**: Focus doesn't trigger context change
- [ ] **3.2.2 On Input**: Input doesn't trigger context change
- [ ] **3.2.3 Consistent Navigation**: Repeated components in same order
- [ ] **3.2.4 Consistent Identification**: Same function = same label
- [ ] **3.3.1 Error Identification**: Errors described in text
- [ ] **3.3.2 Labels or Instructions**: Labels/instructions for inputs
- [ ] **3.3.3 Error Suggestion**: Suggestions for fixing errors
- [ ] **3.3.4 Error Prevention**: Review/confirm/reversible for legal/financial/data

### Robust
- [ ] **4.1.1 Parsing**: Valid HTML (unique IDs, proper nesting)
- [ ] **4.1.2 Name, Role, Value**: Custom components have proper ARIA
- [ ] **4.1.3 Status Messages**: Announced via ARIA live regions

## Automated Testing Setup

### axe-core Integration
```bash
# Install
npm install -D @axe-core/playwright @axe-core/react axe-core
```

```ts
// tests/a11y.test.ts
import { test, expect } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';

test.describe('Accessibility', () => {
  const pages = ['/', '/dashboard', '/settings', '/login', '/checkout'];
  
  pages.forEach(pagePath => {
    test(`${pagePath} - no critical/serious violations`, async ({ page }) => {
      await page.goto(pagePath);
      await page.waitForLoadState('networkidle');
      
      const results = await new AxeBuilder({ page })
        .withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'best-practice'])
        .exclude('.third-party-widget') // Iframe content you can't control
        .analyze();
      
      const criticalSerious = results.violations.filter(
        v => v.impact === 'critical' || v.impact === 'serious'
      );
      
      if (criticalSerious.length > 0) {
        console.table(criticalSerious.map(v => ({
          rule: v.id,
          impact: v.impact,
          nodes: v.nodes.length,
          description: v.description,
          help: v.helpUrl,
        })));
      }
      
      expect(criticalSerious).toEqual([]);
    });
  });
});
```

### React Component Testing
```tsx
// __tests__/Button.a11y.test.tsx
import { render, screen } from '@testing-library/react';
import { axe, toHaveNoViolations } from 'jest-axe';
import { Button } from '@/components/Button';

expect.extend(toHaveNoViolations);

test('Button has no accessibility violations', async () => {
  const { container } = render(<Button>Click me</Button>);
  const results = await axe(container);
  expect(results).toHaveNoViolations();
});

test('Button with icon only has accessible name', async () => {
  const { container } = render(
    <Button aria-label="Delete item">
      <TrashIcon />
    </Button>
  );
  const results = await axe(container);
  expect(results).toHaveNoViolations();
});
```

### CI Integration
```yaml
# .github/workflows/a11y.yml
name: Accessibility
on: [push, pull_request]
jobs:
  a11y:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: '20', cache: 'npm' }
      - run: npm ci
      - run: npm run build
      - run: npm run test:a11y
      # Optional: Upload report
      - uses: actions/upload-artifact@v4
        if: always()
        with:
          name: a11y-report
          path: a11y-results/
```

## Manual Testing Checklist

### Keyboard Navigation
```bash
# Test sequence for every page
1. Tab through entire page — all interactive elements reachable
2. Shift+Tab — reverse order works
3. Enter/Space — activates buttons, links, toggles
4. Arrow keys — navigate menus, tabs, sliders, trees
5. Escape — closes modals, dropdowns, expands
6. Home/End — first/last in lists
7. Page Up/Down — scroll regions
```

### Screen Reader Testing
| Screen Reader | Browser | Key Commands |
|---------------|---------|--------------|
| NVDA (Free) | Firefox/Chrome | NVDA+Space (browse/focus), H (headings), K (links), F (forms) |
| JAWS | Chrome/Edge | Ins+F7 (links), Ins+F6 (headings), Ins+F5 (forms) |
| VoiceOver | Safari | Ctrl+Opt+U (rotor), Ctrl+Opt+Cmd+H (headings) |
| TalkBack | Chrome Android | Swipe right/left, double-tap |

**Test with**: Headings structure, landmarks, form labels, live regions, images, tables

### Zoom & Resize
```bash
# Test at 200%, 400% zoom
# Test at 320px width (mobile)
# Verify:
- No horizontal scrolling (except maps, data tables)
- No content overlap/clipping
- Focus indicators visible
- Touch targets still 44×44px
```

### Color & Contrast
```bash
# Tools: axe DevTools, Colour Contrast Analyser, Stark plugin
# Test:
- All text ≥ 4.5:1 (3:1 for large)
- UI borders, icons ≥ 3:1
- Focus indicators ≥ 3:1 against adjacent
- Error states not color-only
- Links in body text have non-color distinction (underline)
```

## Common Patterns & Fixes

### Focus Management
```tsx
// Skip link (first focusable element)
<a href="#main-content" className="skip-link">
  Skip to main content
</a>

// Skip link styles
.skip-link {
  position: absolute;
  top: -100%;
  left: 16px;
  padding: 12px 24px;
  background: var(--color-primary);
  color: var(--color-on-primary);
  border-radius: 8px;
  z-index: 10000;
  transition: top 0.2s;
}
.skip-link:focus { top: 16px; }

// Focus trap for modals
const useFocusTrap = (active: boolean) => {
  const containerRef = useRef<HTMLDivElement>(null);
  
  useEffect(() => {
    if (!active || !containerRef.current) return;
    
    const container = containerRef.current;
    const focusable = container.querySelectorAll<HTMLElement>(
      'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
    );
    const first = focusable[0];
    const last = focusable[focusable.length - 1];
    
    first?.focus();
    
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key !== 'Tab') return;
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last?.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first?.focus();
      }
    };
    
    container.addEventListener('keydown', handleKeyDown);
    return () => container.removeEventListener('keydown', handleKeyDown);
  }, [active]);
  
  return containerRef;
};

// Restore focus on close
const useRestoreFocus = (open: boolean) => {
  const previousFocus = useRef<HTMLElement | null>(null);
  
  useEffect(() => {
    if (open) previousFocus.current = document.activeElement as HTMLElement;
    else previousFocus.current?.focus();
  }, [open]);
};
```

### Live Regions
```tsx
// Toast/notification announcements
const ToastContainer = () => {
  const [toasts, setToasts] = useState<Toast[]>([]);
  
  return (
    <div 
      role="region" 
      aria-live="polite" 
      aria-label="Notifications"
      className="fixed bottom-4 right-4 z-50 flex flex-col gap-2"
    >
      {toasts.map(toast => (
        <Toast key={toast.id} {...toast} onClose={() => setToasts(t => t.filter(x => x.id !== toast.id))} />
      ))}
    </div>
  );
};

// Form validation announcements
const FormField = ({ label, error, ...props }) => {
  const errorId = useId();
  
  return (
    <div>
      <label>{label}</label>
      <input
        {...props}
        aria-invalid={!!error}
        aria-describedby={error ? errorId : undefined}
      />
      {error && (
        <div id={errorId} role="alert" className="text-error text-sm mt-1">
          {error}
        </div>
      )}
    </div>
  );
};

// Dynamic content updates
const LiveAnnouncer = ({ message, politeness = 'polite' }) => {
  const [announce, setAnnounce] = useState('');
  
  useEffect(() => {
    setAnnounce(message);
    const timer = setTimeout(() => setAnnounce(''), 1000);
    return () => clearTimeout(timer);
  }, [message]);
  
  return (
    <div 
      role="status" 
      aria-live={politeness} 
      aria-atomic="true" 
      className="sr-only"
    >
      {announce}
    </div>
  );
};
```

### Semantic HTML Patterns
```tsx
// ✅ Correct heading hierarchy
<main>
  <h1>Page Title</h1>
  <section>
    <h2>Section Title</h2>
    <article>
      <h3>Article Title</h3>
    </article>
  </section>
</main>

// ✅ Landmarks
<header role="banner">...</header>
<nav role="navigation" aria-label="Main">...</nav>
<main role="main">...</main>
<aside role="complementary">...</aside>
<footer role="contentinfo">...</footer>

// ✅ Lists
<ul>
  <li>Item 1</li>
  <li>Item 2</li>
</ul>

// ✅ Tables
<table>
  <caption>Monthly Sales</caption>
  <thead>
    <tr><th scope="col">Month</th><th scope="col">Revenue</th></tr>
  </thead>
  <tbody>
    <tr><th scope="row">January</th><td>$10,000</td></tr>
  </tbody>
</table>

// ✅ Forms
<form>
  <fieldset>
    <legend>Shipping Address</legend>
    <div>
      <label for="street">Street</label>
      <input id="street" name="street" required autocomplete="street-address">
    </div>
  </fieldset>
  <button type="submit">Continue</button>
</form>
```

### ARIA Patterns (Use Sparingly — Prefer Native HTML)
```tsx
// Custom select (combobox)
<div role="combobox" aria-expanded="false" aria-controls="listbox" aria-owns="listbox">
  <input 
    type="text" 
    role="textbox" 
    aria-autocomplete="list" 
    aria-activedescendant="option-1"
  />
  <ul role="listbox" id="listbox">
    <li role="option" id="option-1" aria-selected="true">Option 1</li>
    <li role="option" id="option-2">Option 2</li>
  </ul>
</div>

// Tabs
<div role="tablist" aria-label="Settings">
  <button role="tab" aria-selected="true" aria-controls="panel-1" id="tab-1">General</button>
  <button role="tab" aria-selected="false" aria-controls="panel-2" id="tab-2" tabindex="-1">Privacy</button>
</div>
<div role="tabpanel" id="panel-1" aria-labelledby="tab-1">...</div>
<div role="tabpanel" id="panel-2" aria-labelledby="tab-2" hidden>...</div>

// Dialog (modal)
<div role="dialog" aria-modal="true" aria-labelledby="dialog-title">
  <h2 id="dialog-title">Confirm Delete</h2>
  <p>Are you sure?</p>
  <button>Cancel</button>
  <button>Delete</button>
</div>
```

## Testing Tools

### Browser Extensions
- **axe DevTools** — In-browser automated testing
- **WAVE** — Visual overlay of issues
- **Lighthouse** — CI-friendly audit
- **Stark** — Contrast, vision simulation
- **Accessibility Insights** — Microsoft's tool

### Command Line
```bash
# Pa11y — CI-friendly
npx pa11y-ci --config .pa11yci.json

# Lighthouse CI
npx lhci autorun

# Custom axe script
node scripts/a11y-audit.js
```

### .pa11yci.json
```json
{
  "defaults": {
    "standard": "WCAG2AA",
    "level": "A,AA",
    "timeout": 30000,
    "wait": 1000,
    "headers": { "Cookie": "auth=..." },
    "reporters": ["cli", "html"],
    "standard": "WCAG2AA"
  },
  "urls": [
    "http://localhost:3000/",
    "http://localhost:3000/dashboard",
    "http://localhost:3000/login"
  ]
}
```

## Remediation Workflow

### 1. Audit → 2. Prioritize → 3. Fix → 4. Verify → 5. Prevent

```markdown
## Issue Template
- **WCAG Criterion**: 1.4.3 Contrast (Minimum)
- **Impact**: Serious
- **Location**: Header navigation links
- **Current**: 3.2:1 (gray on white)
- **Fix**: Change to #374151 (7:1)
- **Test**: axe, manual contrast check
- **Regression**: Add to component library tests
```

### Git Hooks
```json
// package.json
{
  "husky": {
    "hooks": {
      "pre-commit": "lint-staged",
      "pre-push": "npm run test:a11y:changed"
    }
  },
  "lint-staged": {
    "*.{ts,tsx}": ["eslint --fix", "prettier --write"],
    "*.test.{ts,tsx}": ["jest --passWithNoTests"]
  }
}
```

## Accessibility Statement
```html
<!-- /accessibility page -->
<h1>Accessibility Statement</h1>
<p>Last updated: 2026-01-15</p>
<p>This site targets WCAG 2.1 AA compliance.</p>
<h2>Known Issues</h2>
<ul>
  <li>Third-party map widget lacks keyboard support (vendor reported)</li>
</ul>
<h2>Feedback</h2>
<p>Email: accessibility@example.com</p>
```