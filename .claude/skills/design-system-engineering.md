---
name: design-system-engineering
description: Engineering practices for building, maintaining, and scaling design systems
---

# Design System Engineering Skill

## Purpose
Guidelines for creating a maintainable, scalable design system that serves multiple products/teams with consistent UI, accessible components, and clear governance.

## Architecture

### Monorepo Structure (Recommended)
```
design-system/
├── packages/
│   ├── tokens/           # Design tokens (colors, spacing, typography, etc.)
│   ├── core/             # Primitive components (Box, Text, Button, Input)
│   ├── components/       # Composite components (Card, Table, Modal, Select)
│   ├── patterns/         # Feature patterns (FormLayout, DataTable, Wizard)
│   ├── hooks/            # Shared React hooks (useMedia, useDisclosure, etc.)
│   ├── utils/            # Utilities (clsx, formatters, validators)
│   ├── icons/            # Icon system (SVG components, icon font)
│   ├── themes/           # Theme definitions (light, dark, high-contrast, brand)
│   └── docs/             # Documentation site (Storybook, custom)
├── tools/
│   ├── token-transformer/   # Figma → code pipeline
│   ├── visual-regression/   # Chromatic / Percy config
│   ├── a11y-testing/        # axe-core integration
│   └── release/             # Changesets / release-it config
└── turbo.json / pnpm-workspace.yaml
```

### Token Architecture
```json
// tokens/color.json
{
  "$schema": "https://design-tokens.github.io/format/",
  "color": {
    "primitive": {
      "blue": { "50": { "value": "#eff6ff" }, "500": { "value": "#3b82f6" }, "900": { "value": "#1e3a5f" } },
      "red":  { "500": { "value": "#ef4444" } },
      "green":{ "500": { "value": "#22c55e" } },
      "amber":{ "500": { "value": "#f59e0b" } },
      "neutral": { "0": { "value": "#ffffff" }, "950": { "value": "#030712" } }
    },
    "semantic": {
      "background": { "primary": { "value": "{color.primitive.neutral.0}" } },
      "text": { "primary": { "value": "{color.primitive.neutral.950}" } },
      "border": { "default": { "value": "{color.primitive.neutral.200}" } },
      "status": {
        "error": { "value": "{color.primitive.red.500}" },
        "success": { "value": "{color.primitive.green.500}" },
        "warning": { "value": "{color.primitive.amber.500}" },
        "info": { "value": "{color.primitive.blue.500}" }
      },
      "brand": {
        "primary": { "value": "{color.primitive.blue.500}" },
        "onPrimary": { "value": "{color.primitive.neutral.0}" }
      }
    },
    "component": {
      "button": {
        "primary": { "background": "{color.semantic.brand.primary}", "text": "{color.semantic.brand.onPrimary}" }
      }
    }
  }
}
```

**Token Layers**: Primitive → Semantic → Component → never reference primitive directly in components.

### Component API Design

#### Variant Props Pattern (using `class-variance-authority` or `tailwind-variants`)
```tsx
// packages/components/src/Button/Button.tsx
import { tv } from 'tailwind-variants';

const buttonVariants = tv({
  base: 'inline-flex items-center justify-center font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 disabled:opacity-50 disabled:pointer-events-none',
  variants: {
    variant: {
      primary: 'bg-brand-primary text-brand-on-primary hover:bg-brand-primary/90 focus-visible:ring-brand-primary',
      secondary: 'bg-neutral-100 text-neutral-900 hover:bg-neutral-200 focus-visible:ring-neutral-400',
      destructive: 'bg-status-error text-white hover:bg-status-error/90 focus-visible:ring-status-error',
      ghost: 'hover:bg-neutral-100 focus-visible:ring-neutral-400',
      link: 'text-brand-primary underline-offset-4 hover:underline focus-visible:ring-brand-primary',
    },
    size: {
      sm: 'h-8 px-3 text-sm gap-1.5',
      md: 'h-10 px-4 text-sm gap-2',
      lg: 'h-12 px-6 text-base gap-2',
      icon: 'h-10 w-10',
    },
  },
  defaultVariants: { variant: 'primary', size: 'md' },
  compoundVariants: [
    { variant: 'ghost', size: 'icon', class: 'h-8 w-8' },
  ],
});

export interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'primary' | 'secondary' | 'destructive' | 'ghost' | 'link';
  size?: 'sm' | 'md' | 'lg' | 'icon';
  loading?: boolean;
  icon?: React.ReactNode;
  iconPosition?: 'left' | 'right';
}

export const Button = forwardRef<HTMLButtonElement, ButtonProps>(
  ({ className, variant, size, loading, icon, iconPosition = 'left', children, disabled, ...props }, ref) => (
    <button
      ref={ref}
      className={cn(buttonVariants({ variant, size }), className)}
      disabled={disabled || loading}
      aria-busy={loading}
      {...props}
    >
      {loading ? <Spinner className="h-4 w-4" /> : icon && iconPosition === 'left' && <span>{icon}</span>}
      {children}
      {icon && iconPosition === 'right' && <span>{icon}</span>}
    </button>
  )
);
Button.displayName = 'Button';
```

#### Compound Components Pattern
```tsx
// packages/components/src/Select/Select.tsx
const SelectContext = createContext<SelectContextValue | null>(null);

export const Select = Object.assign(
  forwardRef<HTMLDivElement, SelectProps>(({ children, ...props }, ref) => {
    const [value, setValue] = useState<string>('');
    const [open, setOpen] = useState(false);
    return (
      <SelectContext.Provider value={{ value, setValue, open, setOpen, ...props }}>
        <div ref={ref} className="relative inline-block w-full" {...props}>
          {children}
        </div>
      </SelectContext.Provider>
    );
  }),
  {
    Trigger: SelectTrigger,
    Value: SelectValue,
    Content: SelectContent,
    Item: SelectItem,
    Group: SelectGroup,
    Label: SelectLabel,
    Separator: SelectSeparator,
    ScrollUpButton: SelectScrollUpButton,
    ScrollDownButton: SelectScrollDownButton,
  }
);

// Usage
<Select onValueChange={setValue}>
  <Select.Trigger>
    <Select.Value placeholder="Select..." />
  </Select.Trigger>
  <Select.Content>
    <Select.Group>
      <Select.Label>Categories</Select.Label>
      <Select.Item value="electronics">Electronics</Select.Item>
      <Select.Item value="clothing">Clothing</Select.Item>
    </Select.Group>
  </Select.Content>
</Select>
```

### Theming Strategy

#### CSS Variables (Runtime Theming)
```css
/* packages/themes/src/variables.css */
:root {
  /* Light theme (default) */
  --color-background-primary: var(--color-neutral-0);
  --color-text-primary: var(--color-neutral-950);
  --color-border-default: var(--color-neutral-200);
  --color-brand-primary: var(--color-blue-500);
  --color-status-error: var(--color-red-500);
  /* ... */
}

[data-theme="dark"] {
  --color-background-primary: var(--color-neutral-950);
  --color-text-primary: var(--color-neutral-0);
  --color-border-default: var(--color-neutral-800);
  --color-brand-primary: var(--color-blue-400);
  --color-status-error: var(--color-red-400);
}

[data-theme="high-contrast"] {
  --color-background-primary: #000;
  --color-text-primary: #fff;
  --color-border-default: #fff;
  --color-brand-primary: #ffd700;
  --color-status-error: #ff0000;
}
```

#### Theme Provider (React Context)
```tsx
// packages/themes/src/ThemeProvider.tsx
export function ThemeProvider({ 
  children, 
  defaultTheme = 'system',
  storageKey = 'ds-theme',
  onChange 
}: ThemeProviderProps) {
  const [resolvedTheme, setResolvedTheme] = useState<'light' | 'dark'>('light');
  
  useEffect(() => {
    const mediaQuery = window.matchMedia('(prefers-color-scheme: dark)');
    const handleChange = (e: MediaQueryListEvent) => {
      if (currentTheme === 'system') applyTheme(e.matches ? 'dark' : 'light');
    };
    mediaQuery.addEventListener('change', handleChange);
    return () => mediaQuery.removeEventListener('change', handleChange);
  }, []);
  
  const applyTheme = (theme: 'light' | 'dark') => {
    document.documentElement.dataset.theme = theme;
    setResolvedTheme(theme);
    localStorage.setItem(storageKey, theme);
    onChange?.(theme);
  };
  
  return (
    <ThemeContext.Provider value={{ theme: currentTheme, resolvedTheme, setTheme: applyTheme }}>
      {children}
    </ThemeContext.Provider>
  );
}
```

## Build & Distribution

### Package Exports (package.json)
```json
{
  "name": "@design-system/components",
  "version": "1.0.0",
  "type": "module",
  "exports": {
    ".": {
      "types": "./dist/index.d.ts",
      "import": "./dist/index.js",
      "require": "./dist/index.cjs"
    },
    "./button": {
      "types": "./dist/button.d.ts",
      "import": "./dist/button.js",
      "require": "./dist/button.cjs"
    },
    "./styles.css": "./dist/styles.css"
  },
  "sideEffects": ["./styles.css"],
  "peerDependencies": {
    "react": ">=18",
    "react-dom": ">=18"
  }
}
```

### CSS Strategy
- **Option A**: CSS-in-JS (Panda CSS, Stitches) — co-located, type-safe, zero-runtime
- **Option B**: Tailwind CSS + `@tailwindcss/typography` — utility-first, tree-shakeable
- **Option C**: Vanilla CSS + CSS Modules — minimal dependencies, native

**Recommendation**: Panda CSS or Tailwind v4 for new systems; CSS Modules for migration.

## Versioning & Releases

### Changesets Workflow
```bash
# 1. Create changeset
pnpm changeset

# 2. Version bump (auto-generates CHANGELOG)
pnpm changeset version

# 3. Publish
pnpm changeset publish
```

### Release Channels
- `latest` — stable, semver
- `next` — pre-release (canary/beta)
- `legacy` — long-term support for major-1

## Quality Gates

### Pre-commit (Husky + lint-staged)
```json
{
  "lint-staged": {
    "*.{ts,tsx}": ["eslint --fix", "prettier --write"],
    "*.{json,md,css}": ["prettier --write"],
    "*.test.{ts,tsx}": ["jest --passWithNoTests"]
  }
}
```

### CI Pipeline
```yaml
# .github/workflows/ci.yml
jobs:
  typecheck: pnpm tsc --noEmit
  lint: pnpm eslint .
  test: pnpm vitest run --coverage
  a11y: pnpm test:a11y
  visual: pnpm chromatic --exit-once-uploaded
  build: pnpm turbo run build
  size: pnpm bundlewatch
```

### Bundle Size Budgets
```json
// bundlewatch.config.json
{
  "files": [
    { "path": "dist/index.js", "maxSize": "15 kB" },
    { "path": "dist/button.js", "maxSize": "3 kB" },
    { "path": "dist/select.js", "maxSize": "8 kB" }
  ]
}
```

## Documentation

### Storybook Structure
```
.stories/
├── Introduction.stories.mdx
├── Foundations/
│   ├── Colors.stories.tsx
│   ├── Typography.stories.tsx
│   ├── Spacing.stories.tsx
│   └── Motion.stories.tsx
├── Components/
│   ├── Button.stories.tsx
│   ├── Input.stories.tsx
│   └── ...
├── Patterns/
│   ├── FormLayout.stories.tsx
│   └── DataTable.stories.tsx
└── Theming/
    ├── LightDark.stories.tsx
    └── CustomBrand.stories.tsx
```

### Component Documentation Template
```mdx
<!-- Button.stories.tsx -->
import type { Meta, StoryObj } from '@storybook/react';
import { Button } from './Button';

const meta: Meta<typeof Button> = {
  title: 'Components/Button',
  component: Button,
  tags: ['autodocs'],
  argTypes: {
    variant: { control: 'select', options: ['primary', 'secondary', 'destructive', 'ghost', 'link'] },
    size: { control: 'select', options: ['sm', 'md', 'lg', 'icon'] },
    loading: { control: 'boolean' },
    disabled: { control: 'boolean' },
  },
};
export default meta;
type Story = StoryObj<typeof Button>;

export const Primary: Story = { args: { variant: 'primary', children: 'Button' } };
export const Loading: Story = { args: { loading: true, children: 'Loading...' } };
```

## Migration Strategy

### Adoption Path
1. **Shadow mode** — new components alongside old, no breaking changes
2. **Incremental migration** — one route/page at a time
3. **Codemods** — `jscodeshift` transforms for common patterns
4. **Deprecation policy** — 2 major versions before removal

### Codemod Example
```js
// codemods/replace-old-button.js
module.exports = (fileInfo, api) => {
  const j = api.jscodeshift;
  const root = j(fileInfo.source);
  
  return root
    .find(j.JSXElement, { openingElement: { name: { name: 'OldButton' } } })
    .replaceWith(path => {
      const props = path.node.openingElement.attributes;
      const variant = props.find(a => a.name?.name === 'type')?.value?.value || 'primary';
      return j.jsxElement(
        j.jsxOpeningElement(j.jsxIdentifier('Button'), [
          j.jsxAttribute(j.jsxIdentifier('variant'), j.stringLiteral(variant)),
          ...props.filter(a => a.name?.name !== 'type'),
        ]),
        j.jsxClosingElement(j.jsxIdentifier('Button')),
        path.node.children
      );
    })
    .toSource({ quote: 'single' });
};
```

## Governance

### RFC Process
1. **Proposal** — GitHub Discussion with template (motivation, API, migration, breaking changes)
2. **Review** — 2 weeks minimum, core team + affected teams
3. **Decision** — Accept / Reject / Defer with rationale
4. **Implementation** — Tracked in project board

### Contribution Model
- **Core team** — owns architecture, tokens, primitives, release
- **Community** — patterns, docs, bug fixes, translations
- **Consumers** — feedback, bug reports, feature requests

## Metrics
- **Adoption rate**: % of product components using DS
- **Bundle size**: trend over time
- **A11y violations**: zero critical/high in CI
- **Visual regression**: 0 unexpected changes
- **Developer satisfaction**: quarterly survey