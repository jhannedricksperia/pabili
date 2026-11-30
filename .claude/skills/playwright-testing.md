---
name: playwright-testing
description: Playwright testing patterns - E2E testing, visual regression, API testing, mobile testing, and CI/CD integration
---

# Playwright Testing Skill

## Purpose
Complete Playwright implementation for end-to-end testing, visual regression, API testing, mobile testing, and CI/CD integration.

## Setup

### Installation
```bash
npm init playwright@latest
# Select: TypeScript, Tests folder: tests, GitHub Actions: yes
npm install -D @playwright/test
npx playwright install
```

### Configuration
```typescript
// playwright.config.ts
import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: './tests',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: [
    ['html', { outputFolder: 'playwright-report', open: 'never' }],
    ['json', { outputFile: 'test-results/results.json' }],
    ['junit', { outputFile: 'test-results/junit.xml' }],
  ],
  use: {
    baseURL: process.env.PLAYWRIGHT_BASE_URL || 'http://localhost:8000',
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
    actionTimeout: 10000,
    navigationTimeout: 30000,
  },
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
    {
      name: 'firefox',
      use: { ...devices['Desktop Firefox'] },
    },
    {
      name: 'webkit',
      use: { ...devices['Desktop Safari'] },
    },
    {
      name: 'mobile-chrome',
      use: { ...devices['Pixel 5'] },
    },
    {
      name: 'mobile-safari',
      use: { ...devices['iPhone 12'] },
    },
    {
      name: 'tablet',
      use: { ...devices['iPad Pro'] },
    },
  ],
  webServer: {
    command: 'php artisan serve --host=0.0.0.0 --port=8000',
    url: 'http://localhost:8000',
    reuseExistingServer: !process.env.CI,
    timeout: 120000,
  },
});
```

## Page Object Model

### Base Page
```typescript
// tests/pages/BasePage.ts
import { Page, Locator, expect } from '@playwright/test';

export class BasePage {
  constructor(protected page: Page) {}

  async goto(path: string) {
    await this.page.goto(path);
    await this.page.waitForLoadState('networkidle');
  }

  async click(locator: string | Locator) {
    await this.page.locator(locator).click();
  }

  async fill(locator: string | Locator, value: string) {
    await this.page.locator(locator).fill(value);
  }

  async expectVisible(locator: string | Locator) {
    await expect(this.page.locator(locator)).toBeVisible();
  }

  async expectText(locator: string | Locator, text: string) {
    await expect(this.page.locator(locator)).toHaveText(text);
  }

  async waitForApiResponse(urlPattern: string | RegExp) {
    return this.page.waitForResponse(urlPattern);
  }
}
```

### POS Page
```typescript
// tests/pages/PosPage.ts
import { Page, Locator, expect } from '@playwright/test';
import { BasePage } from './BasePage';

export class PosPage extends BasePage {
  // Selectors
  readonly productGrid = this.page.locator('[data-testid="product-grid"]');
  readonly productCard = (name: string) => this.page.locator(`[data-testid="product-${name}"]`);
  readonly cartItems = this.page.locator('[data-testid="cart-items"] .cart-item');
  readonly subtotal = this.page.locator('[data-testid="subtotal"]');
  readonly taxAmount = this.page.locator('[data-testid="tax-amount"]');
  readonly totalAmount = this.page.locator('[data-testid="total-amount"]');
  readonly paymentButtons = this.page.locator('[data-testid^="payment-"]');
  readonly cashInput = this.page.locator('[data-testid="cash-input"]');
  readonly completeSaleBtn = this.page.locator('[data-testid="complete-sale"]');
  readonly receiptModal = this.page.locator('[data-testid="receipt-modal"]');
  readonly barcodeScanner = this.page.locator('[data-testid="barcode-scanner"]');

  async addProductToCart(productName: string, quantity = 1) {
    for (let i = 0; i < quantity; i++) {
      await this.productCard(productName).click();
    }
    await this.expectCartCount(quantity);
  }

  async expectCartCount(count: number) {
    await expect(this.cartItems).toHaveCount(count);
  }

  async expectTotals(subtotal: number, tax: number, total: number) {
    await expect(this.subtotal).toHaveText(`₱${subtotal.toLocaleString()}`);
    await expect(this.taxAmount).toHaveText(`₱${tax.toLocaleString()}`);
    await expect(this.totalAmount).toHaveText(`₱${total.toLocaleString()}`);
  }

  async payWithCash(amount: number) {
    await this.click('[data-testid="payment-cash"]');
    await this.cashInput.fill(amount.toString());
    await this.completeSaleBtn.click();
    await this.expectVisible(this.receiptModal);
  }

  async scanBarcode(barcode: string) {
    await this.barcodeScanner.fill(barcode);
    await this.barcodeScanner.press('Enter');
  }

  async voidSale() {
    await this.click('[data-testid="void-sale"]');
    await this.page.locator('[data-testid="confirm-void"]').click();
  }
}
```

## Test Suites

### POS Flow Tests
```typescript
// tests/pos/sale-flow.spec.ts
import { test, expect } from '@playwright/test';
import { PosPage } from '../pages/PosPage';
import { LoginPage } from '../pages/LoginPage';

test.describe('POS Sale Flow', () => {
  let posPage: PosPage;
  let loginPage: LoginPage;

  test.beforeEach(async ({ page }) => {
    posPage = new PosPage(page);
    loginPage = new LoginPage(page);
    
    await loginPage.goto('/login');
    await loginPage.login('cashier@test.com', 'password123');
    await posPage.goto('/pos');
  });

  test('complete cash sale', async () => {
    // Add products
    await posPage.addProductToCart('Coca Cola 500ml', 2);
    await posPage.addProductToCart('Chips', 1);
    
    // Verify totals (₱25 * 2 + ₱15 = ₱65 + 12% VAT = ₱72.80)
    await posPage.expectTotals(6500, 780, 7280);
    
    // Pay with cash
    await posPage.payWithCash(10000); // ₱100.00
    
    // Verify receipt
    await expect(posPage.page.locator('[data-testid="receipt-total"]')).toHaveText('₱72.80');
    await expect(posPage.page.locator('[data-testid="receipt-change"]')).toHaveText('₱27.20');
  });

  test('scan barcode adds product', async () => {
    await posPage.scanBarcode('4800012345678'); // Coca Cola barcode
    await posPage.expectCartCount(1);
    await posPage.expectTotals(2500, 300, 2800);
  });

  test('void sale clears cart', async () => {
    await posPage.addProductToCart('Water', 1);
    await posPage.voidSale();
    await posPage.expectCartCount(0);
    await posPage.expectTotals(0, 0, 0);
  });

  test('apply discount', async () => {
    await posPage.addProductToCart('Premium Item', 1);
    await posPage.click('[data-testid="discount-btn"]');
    await posPage.fill('[data-testid="discount-percent"]', '10');
    await posPage.click('[data-testid="apply-discount"]');
    // ₱100 - 10% = ₱90 + 12% VAT = ₱100.80
    await posPage.expectTotals(9000, 1080, 10080);
  });
});
```

### Visual Regression Tests
```typescript
// tests/visual/pos-visual.spec.ts
import { test, expect } from '@playwright/test';
import { PosPage } from '../pages/PosPage';

test.describe('Visual Regression - POS', () => {
  test('POS screen matches baseline', async ({ page }) => {
    const posPage = new PosPage(page);
    await posPage.goto('/pos');
    await posPage.addProductToCart('Test Product', 2);
    
    // Full page screenshot
    await expect(page).toHaveScreenshot('pos-with-items.png', {
      fullPage: true,
      animations: 'disabled',
      threshold: 0.2,
    });
  });

  test('Receipt modal matches baseline', async ({ page }) => {
    const posPage = new PosPage(page);
    await posPage.goto('/pos');
    await posPage.addProductToCart('Test Product', 1);
    await posPage.payWithCash(10000);
    
    // Element screenshot
    await expect(posPage.receiptModal).toHaveScreenshot('receipt-modal.png', {
      animations: 'disabled',
      threshold: 0.1,
    });
  });

  test('Mobile POS layout', async ({ page }) => {
    await page.setViewportSize({ width: 375, height: 667 });
    const posPage = new PosPage(page);
    await posPage.goto('/pos');
    await posPage.addProductToCart('Mobile Product', 1);
    
    await expect(page).toHaveScreenshot('pos-mobile.png', {
      fullPage: true,
      animations: 'disabled',
    });
  });
});
```

### API Testing
```typescript
// tests/api/sales-api.spec.ts
import { test, expect, request } from '@playwright/test';

test.describe('Sales API', () => {
  let apiContext: request.APIRequestContext;
  let authToken: string;

  test.beforeAll(async () => {
    apiContext = await request.newContext({
      baseURL: 'http://localhost:8000/api',
      extraHTTPHeaders: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    });
    
    // Login to get token
    const loginResponse = await apiContext.post('/login', {
      data: { email: 'api@test.com', password: 'password123' },
    });
    authToken = (await loginResponse.json()).token;
  });

  test.afterAll(async () => {
    await apiContext.dispose();
  });

  test('create sale', async () => {
    const response = await apiContext.post('/sales', {
      headers: { 'Authorization': `Bearer ${authToken}` },
      data: {
        items: [
          { product_id: 1, quantity: 2, unit_price: 2500 },
          { product_id: 2, quantity: 1, unit_price: 1500 },
        ],
        payment: { type: 'cash', amount: 7280 },
      },
    });
    
    expect(response.ok()).toBeTruthy();
    const sale = await response.json();
    expect(sale.status).toBe('completed');
    expect(sale.total_amount).toBe(7280);
  });

  test('get sale by id', async () => {
    const createResponse = await apiContext.post('/sales', {
      headers: { 'Authorization': `Bearer ${authToken}` },
      data: { items: [{ product_id: 1, quantity: 1, unit_price: 10000 }], payment: { type: 'cash', amount: 11200 } },
    });
    const sale = await createResponse.json();
    
    const response = await apiContext.get(`/sales/${sale.id}`, {
      headers: { 'Authorization': `Bearer ${authToken}` },
    });
    
    expect(response.ok()).toBeTruthy();
    const fetched = await response.json();
    expect(fetched.id).toBe(sale.id);
  });

  test('list sales with filters', async () => {
    const response = await apiContext.get('/sales', {
      headers: { 'Authorization': `Bearer ${authToken}` },
      params: {
        date_from: '2024-01-01',
        date_to: '2024-01-31',
        status: 'completed',
        page: 1,
        per_page: 20,
      },
    });
    
    expect(response.ok()).toBeTruthy();
    const data = await response.json();
    expect(data.data).toBeInstanceOf(Array);
    expect(data.meta).toHaveProperty('total');
  });
});
```

### Mobile Testing
```typescript
// tests/mobile/pos-mobile.spec.ts
import { test, expect } from '@playwright/test';
import { PosPage } from '../pages/PosPage';

test.describe.configure({ retries: 2 });

test.describe('Mobile POS', () => {
  test.use({ ...devices['iPhone 12'] });
  
  let posPage: PosPage;

  test.beforeEach(async ({ page }) => {
    posPage = new PosPage(page);
    await posPage.goto('/pos');
  });

  test('touch interactions work', async () => {
    // Tap product
    await posPage.productCard('Coca Cola').tap();
    await posPage.expectCartCount(1);
    
    // Swipe to next category
    await posPage.page.locator('[data-testid="category-tabs"]').swipe('left');
  });

  test('virtual keyboard handling', async () => {
    await posPage.click('[data-testid="payment-cash"]');
    await posPage.cashInput.tap();
    await posPage.cashInput.fill('50000');
    // Keyboard should not cover input
    await expect(posPage.cashInput).toBeVisible();
  });

  test('orientation change', async ({ page }) => {
    await posPage.addProductToCart('Test', 1);
    
    // Rotate to landscape
    await page.setViewportSize({ width: 844, height: 390 });
    await posPage.expectCartCount(1);
    
    // Rotate back
    await page.setViewportSize({ width: 390, height: 844 });
    await posPage.expectCartCount(1);
  });
});
```

## Test Data Management

### Test Database Seeding
```typescript
// tests/fixtures/test-data.ts
import { test as base, APIRequestContext } from '@playwright/test';

interface TestFixtures {
  api: APIRequestContext;
  testData: {
    products: Array<{ id: number; name: string; price: number }>;
    users: Array<{ email: string; password: string; role: string }>;
  };
}

export const test = base.extend<TestFixtures>({
  api: async ({}, use) => {
    const api = await request.newContext({ baseURL: 'http://localhost:8000/api' });
    await use(api);
    await api.dispose();
  },
  
  testData: async ({ api }, use) => {
    // Seed test data via API
    const products = await seedProducts(api);
    const users = await seedUsers(api);
    await use({ products, users });
    
    // Cleanup
    await cleanupTestData(api);
  },
});

async function seedProducts(api: APIRequestContext) {
  const products = [
    { name: 'Coca Cola 500ml', price: 2500, barcode: '4800012345678' },
    { name: 'Chips', price: 1500, barcode: '4800012345685' },
    { name: 'Water 1L', price: 1000, barcode: '4800012345692' },
  ];
  
  const created = [];
  for (const p of products) {
    const res = await api.post('/products', { data: p });
    created.push(await res.json());
  }
  return created;
}
```

## CI/CD Integration

### GitHub Actions
```yaml
# .github/workflows/e2e.yml
name: E2E Tests

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]
  schedule:
    - cron: '0 2 * * *'  # Nightly

jobs:
  e2e:
    timeout-minutes: 60
    runs-on: ubuntu-latest
    strategy:
      matrix:
        project: [chromium, firefox, webkit, mobile-chrome, mobile-safari]
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
      
      - name: Install Dependencies
        run: npm ci
      
      - name: Install Playwright
        run: npx playwright install --with-deps ${{ matrix.project }}
      
      - name: Start Application
        run: |
          cp .env.testing .env
          docker-compose -f docker-compose.test.yml up -d
          sleep 10
          php artisan migrate --force --seed
          php artisan serve --host=0.0.0.0 --port=8000 &
      
      - name: Run Tests
        run: npx playwright test --project=${{ matrix.project }}
        env:
          PLAYWRIGHT_BASE_URL: http://localhost:8000
      
      - name: Upload Report
        uses: actions/upload-artifact@v3
        if: always()
        with:
          name: playwright-report-${{ matrix.project }}
          path: playwright-report/
          retention-days: 7
      
      - name: Upload Test Results
        uses: actions/upload-artifact@v3
        if: always()
        with:
          name: test-results-${{ matrix.project }}
          path: test-results/
          retention-days: 7

  visual-regression:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: '20'
      - run: npm ci
      - run: npx playwright install --with-deps chromium
      - name: Run Visual Tests
        run: npx playwright test tests/visual --project=chromium
      - name: Compare Screenshots
        run: |
          # Use pixelmatch or similar for comparison
          npx playwright test --update-snapshots
```

## Debugging

### Trace Viewer
```bash
# Run with traces
npx playwright test --trace on

# View trace
npx playwright show-trace trace.zip
```

### Debug Mode
```bash
# Interactive debug
npx playwright test --debug

# Headed mode
npx playwright test --headed
```

### Selective Testing
```bash
# Run specific test file
npx playwright test tests/pos/sale-flow.spec.ts

# Run tests matching pattern
npx playwright test -g "cash sale"

# Run only failed tests
npx playwright test --last-failed
```

## Best Practices

1. **Use data-testid attributes** for reliable selectors
2. **Page Object Model** for maintainability
3. **Test isolation** - each test independent
4. **API-first setup** - seed data via API, not UI
5. **Parallel execution** - use projects for cross-browser
6. **Retry flaky tests** - configure retries in CI
7. **Visual regression** - baseline images in repo
8. **Trace on failure** - debug CI failures easily