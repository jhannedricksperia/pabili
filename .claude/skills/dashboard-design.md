---
name: dashboard-design
description: Dashboard and data visualization UI patterns for analytics, monitoring, and business intelligence interfaces
---

# Dashboard Design Skill

## Purpose
Design principles and patterns for effective dashboards — glanceable, actionable, and scalable across devices.

## Dashboard Anatomy

### Layout Structure
```
┌─────────────────────────────────────────────────────────────┐
│  Header: Title | Time Range | Actions (Export, Share, ⚙️)  │  56-64px
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌────────┐ │
│  │  KPI Card   │ │  KPI Card   │ │  KPI Card   │ │ KPI    │ │  Key Metrics Row
│  │  (Primary)  │ │  (Secondary)│ │  (Tertiary) │ │ Card   │ │  (4-6 cards)
│  └─────────────┘ └─────────────┘ └─────────────┘ └────────┘ │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────┐ ┌───────────────────────────┐  │
│  │   Primary Chart         │ │   Secondary Chart/Table   │  │  Main Content
│  │   (Trend, Overview)     │ │   (Breakdown, Detail)     │  │
│  └─────────────────────────┘ └───────────────────────────┘  │
├─────────────────────────────────────────────────────────────┤
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐         │
│  │  Detail 1    │ │  Detail 2    │ │  Detail 3    │         │  Supporting
│  │  (Table/     │ │  (Chart/     │ │  (List/      │         │  Sections
│  │   Chart)     │ │   Table)     │ │   Activity)  │         │
│  └──────────────┘ └──────────────┘ └──────────────┘         │
└─────────────────────────────────────────────────────────────┘
```

### Responsive Grid
```css
.dashboard-grid {
  display: grid;
  gap: 16px;
  grid-template-columns: 1fr;
}

@media (min-width: 600px) {
  .dashboard-grid {
    grid-template-columns: repeat(2, 1fr);
  }
}

@media (min-width: 840px) {
  .dashboard-grid {
    grid-template-columns: repeat(4, 1fr);
  }
}

@media (min-width: 1200px) {
  .dashboard-grid {
    grid-template-columns: repeat(12, 1fr);
  }
}

/* KPI Row: 4 cards = 3 cols each on 12-col grid */
.kpi-card { grid-column: span 3; }

/* Primary chart: 8 cols, Secondary: 4 cols */
.primary-chart { grid-column: span 8; }
.secondary-chart { grid-column: span 4; }

/* Detail row: 3 cards = 4 cols each */
.detail-card { grid-column: span 4; }
```

## KPI Card Design

### Primary KPI (Most Important Metric)
```tsx
const PrimaryKPI = ({
  label,
  value,
  trend,
  trendLabel,
  sparkline,
  target,
  status,
}) => (
  <article className="kpi-card p-6 bg-surface rounded-xl border border-outline-variant">
    <div className="flex items-start justify-between mb-4">
      <div>
        <p className="text-label-large text-on-surface-variant">{label}</p>
        {target && (
          <p className="text-body-small text-on-surface-variant/70 mt-1">
            Target: {formatNumber(target)}
          </p>
        )}
      </div>
      {status && (
        <span className={cn(
          'px-2 py-0.5 rounded-full text-label-small font-medium',
          status === 'good' && 'bg-success-container text-on-success-container',
          status === 'warning' && 'bg-warning-container text-on-warning-container',
          status === 'critical' && 'bg-error-container text-on-error-container'
        )}>
          {status}
        </span>
      )}
    </div>
    
    <div className="flex items-end gap-4 mb-3">
      <p className="text-[48px] font-medium text-on-surface tabular-nums">
        {value}
      </p>
      {trend !== null && (
        <div className={cn(
          'flex items-center gap-1 text-label-large font-medium',
          trend > 0 ? 'text-success' : trend < 0 ? 'text-error' : 'text-on-surface-variant'
        )}>
          {trend > 0 ? <TrendingUp className="size-5" /> : trend < 0 ? <TrendingDown className="size-5" /> : <Minus className="size-5" />}
          <span className="tabular-nums">{Math.abs(trend)}%</span>
          <span className="text-body-small text-on-surface-variant">{trendLabel}</span>
        </div>
      )}
    </div>
    
    {sparkline && (
      <div className="h-16 w-full" aria-hidden="true">
        <Sparkline data={sparkline} color="var(--color-primary)" />
      </div>
    )}
  </article>
);
```

### KPI Variants
```tsx
// Compact KPI (for dense grids)
const CompactKPI = ({ label, value, trend }) => (
  <div className="p-4 bg-surface rounded-lg border border-outline-variant">
    <p className="text-label-small text-on-surface-variant mb-1">{label}</p>
    <div className="flex items-baseline justify-between">
      <p className="text-title-large font-medium text-on-surface tabular-nums">{value}</p>
      {trend && (
        <span className={cn(
          'text-label-small font-medium flex items-center gap-1',
          trend > 0 ? 'text-success' : 'text-error'
        )}>
          {trend > 0 ? '▲' : '▼'} {Math.abs(trend)}%
        </span>
      )}
    </div>
  </div>
);

// Comparison KPI (Current vs Previous)
const ComparisonKPI = ({ label, current, previous, unit }) => {
  const change = previous ? ((current - previous) / previous) * 100 : 0;
  return (
    <div className="p-4 bg-surface rounded-lg border border-outline-variant">
      <p className="text-label-small text-on-surface-variant mb-2">{label}</p>
      <div className="grid grid-cols-2 gap-4">
        <div>
          <p className="text-body-small text-on-surface-variant">Current</p>
          <p className="text-title-large font-medium text-on-surface tabular-nums">
            {formatNumber(current)}{unit}
          </p>
        </div>
        <div>
          <p className="text-body-small text-on-surface-variant">Previous</p>
          <p className="text-title-large font-medium text-on-surface tabular-nums">
            {formatNumber(previous)}{unit}
          </p>
        </div>
      </div>
      <div className="mt-3 flex items-center gap-1 text-label-medium font-medium" 
           className={change >= 0 ? 'text-success' : 'text-error'}>
        {change >= 0 ? '▲' : '▼'} {Math.abs(change).toFixed(1)}%
      </div>
    </div>
  );
};
```

## Chart Selection Guide

| Data Question | Chart Type | Max Series |
|---------------|------------|------------|
| Trend over time | Line chart | 4-5 |
| Part-to-whole | Donut/Pie | 5-7 slices |
| Comparison (categorical) | Bar chart (horizontal) | 10-15 |
| Comparison (time) | Column chart | 12-20 |
| Distribution | Histogram/Box plot | 1 |
| Correlation | Scatter plot | 3-4 |
| Flow/Process | Sankey/Funnel | 5-7 stages |
| Geo data | Choropleth/Map | 1 metric |
| Real-time | Sparkline/Area | 1-2 |

### Chart Implementation (Recharts Example)
```tsx
// Line Chart with best practices
const TrendChart = ({ data, xKey, yKeys, colors, height = 300 }) => (
  <ResponsiveContainer width="100%" height={height}>
    <LineChart data={data} margin={{ top: 8, right: 16, left: 0, bottom: 0 }}>
      <CartesianGrid 
        strokeDasharray="4 4" 
        stroke="var(--color-outline-variant)"
        vertical={false}
      />
      <XAxis
        dataKey={xKey}
        tick={{ fontSize: 12, fill: 'var(--color-on-surface-variant)' }}
        axisLine={{ stroke: 'var(--color-outline-variant)' }}
        tickLine={false}
        interval="preserveStartEnd"
      />
      <YAxis
        tick={{ fontSize: 12, fill: 'var(--color-on-surface-variant)' }}
        axisLine={false}
        tickLine={false}
        tickFormatter={formatCompactNumber}
      />
      <Tooltip
        content={<CustomTooltip />}
        wrapperStyle={{ 
          background: 'var(--color-surface-container)', 
          border: '1px solid var(--color-outline-variant)',
          borderRadius: '12px',
          boxShadow: 'var(--shadow-3)'
        }}
      />
      <Legend 
        wrapperStyle={{ paddingTop: 8 }}
        formatter={value => <span className="text-body-medium">{value}</span>}
      />
      {yKeys.map((key, i) => (
        <Line
          key={key}
          type="monotone"
          dataKey={key}
          stroke={colors[i]}
          strokeWidth={2}
          dot={false}
          activeDot={{ r: 6, strokeWidth: 2 }}
          isAnimationActive={false}
        />
      ))}
    </LineChart>
  </ResponsiveContainer>
);

// Custom Tooltip
const CustomTooltip = ({ active, payload, label }) => {
  if (!active) return null;
  return (
    <div className="p-3 min-w-[160px]">
      <p className="text-label-medium text-on-surface-variant mb-2">{label}</p>
      {payload.map((entry, i) => (
        <div key={i} className="flex items-center gap-2 text-body-medium">
          <span 
            className="w-3 h-3 rounded-full" 
            style={{ backgroundColor: entry.color }} 
          />
          <span className="text-on-surface">{entry.name}:</span>
          <span className="font-medium tabular-nums ml-auto">
            {formatNumber(entry.value)}
          </span>
        </div>
      ))}
    </div>
  );
};
```

### Accessible Charts
```tsx
// Always provide data table alternative
const AccessibleChart = ({ data, chartTitle, chartComponent }) => (
  <section aria-labelledby="chart-title" className="space-y-4">
    <div className="flex items-center justify-between">
      <h2 id="chart-title" className="text-title-large text-on-surface">{chartTitle}</h2>
      <button
        className="btn-outlined text-sm"
        onClick={() => downloadCSV(data, chartTitle)}
      >
        <DownloadIcon className="size-4 mr-1" />
        Download Data
      </button>
    </div>
    
    <div role="img" aria-label={`${chartTitle} chart`}>
      {chartComponent}
    </div>
    
    {/* Visually hidden data table for screen readers */}
    <table className="sr-only" aria-hidden="false">
      <caption>{chartTitle} data</caption>
      <thead>
        <tr>{Object.keys(data[0]).map(k => <th key={k}>{k}</th>)}</tr>
      </thead>
      <tbody>
        {data.map((row, i) => (
          <tr key={i}>{Object.values(row).map((v, j) => <td key={j}>{v}</td>)}</tr>
        ))}
      </tbody>
    </table>
  </section>
);
```

## Data Tables

### Feature-Rich Table
```tsx
const DataTable = ({ 
  columns, 
  data, 
  sortable = true, 
  filterable = true,
  pagination = true,
  pageSize = 25,
  rowKey,
  onRowClick,
  selection,
  onSelectionChange,
}) => {
  const [sort, setSort] = useState({ key: null, direction: 'asc' });
  const [filters, setFilters] = useState({});
  const [page, setPage] = useState(0);
  
  // Process data (sort, filter, paginate)
  const processedData = useMemo(() => {
    let result = [...data];
    
    // Filter
    Object.entries(filters).forEach(([key, value]) => {
      if (value) result = result.filter(row => 
        String(row[key]).toLowerCase().includes(value.toLowerCase())
      );
    });
    
    // Sort
    if (sort.key) {
      result.sort((a, b) => {
        const dir = sort.direction === 'asc' ? 1 : -1;
        return a[sort.key] > b[sort.key] ? dir : -dir;
      });
    }
    
    // Paginate
    if (pagination) {
      const start = page * pageSize;
      result = result.slice(start, start + pageSize);
    }
    
    return result;
  }, [data, sort, filters, page, pageSize, pagination]);
  
  return (
    <div className="overflow-x-auto rounded-lg border border-outline-variant bg-surface">
      {/* Toolbar */}
      <div className="p-4 border-b border-outline-variant flex flex-wrap gap-4">
        {filterable && columns.filter(c => c.filterable).map(col => (
          <input
            key={col.key}
            type="search"
            placeholder={`Filter ${col.header}`}
            value={filters[col.key] || ''}
            onChange={e => setFilters(f => ({ ...f, [col.key]: e.target.value }))}
            className="w-48 px-3 py-2 text-sm border border-outline rounded-lg
              bg-surface-container focus:border-primary focus:outline-none focus:ring-1 focus:ring-primary"
            aria-label={`Filter ${col.header}`}
          />
        ))}
        <div className="flex-1" />
        {selection && (
          <button
            className="btn-outlined text-sm"
            disabled={selection.size === 0}
            onClick={() => {/* bulk action */}}
          >
            Actions ({selection.size})
          </button>
        )}
      </div>
      
      {/* Table */}
      <table className="w-full" role="grid">
        <thead className="bg-surface-container-low">
          <tr>
            {selection && (
              <th className="px-4 py-3">
                <input
                  type="checkbox"
                  checked={selection.size === data.length && data.length > 0}
                  indeterminate={selection.size > 0 && selection.size < data.length}
                  onChange={e => e.target.checked ? onSelectionChange(new Set(data.map(rowKey))) : onSelectionChange(new Set())}
                  aria-label="Select all rows"
                />
              </th>
            )}
            {columns.map(col => (
              <th
                key={col.key}
                className={cn(
                  'px-4 py-3 text-left text-label-medium font-medium text-on-surface-variant',
                  sortable && col.sortable && 'cursor-pointer hover:text-on-surface',
                  col.align === 'right' && 'text-right',
                  col.align === 'center' && 'text-center'
                )}
                onClick={sortable && col.sortable ? () => setSort(s => 
                  s.key === col.key ? { ...s, direction: s.direction === 'asc' ? 'desc' : 'asc' } : { key: col.key, direction: 'asc' }
                ) : undefined}
                aria-sort={sort.key === col.key ? (sort.direction === 'asc' ? 'ascending' : 'descending') : 'none'}
                scope="col"
              >
                <div className="flex items-center gap-1">
                  {col.header}
                  {sortable && col.sortable && sort.key === col.key && (
                    <span className="text-body-small">{sort.direction === 'asc' ? '↑' : '↓'}</span>
                  )}
                </div>
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {processedData.map((row, i) => (
            <tr
              key={rowKey(row)}
              className={cn(
                'border-t border-outline-variant/50',
                'hover:bg-surface-container-lowest',
                'transition-colors duration-100',
                onRowClick && 'cursor-pointer',
                selection.has(rowKey(row)) && 'bg-primary-container/20'
              )}
              onClick={onRowClick ? () => onRowClick(row) : undefined}
              tabIndex={onRowClick ? 0 : undefined}
              onKeyDown={onRowClick ? e => { if (e.key === 'Enter' || e.key === ' ') onRowClick(row); } : undefined}
            >
              {selection && (
                <td className="px-4 py-3">
                  <input
                    type="checkbox"
                    checked={selection.has(rowKey(row))}
                    onChange={e => onSelectionChange(new Set(
                      e.target.checked ? [...selection, rowKey(row)] : [...selection].filter(k => k !== rowKey(row))
                    ))}
                    onClick={e => e.stopPropagation()}
                    aria-label={`Select row ${i + 1}`}
                  />
                </td>
              )}
              {columns.map(col => (
                <td
                  key={col.key}
                  className={cn(
                    'px-4 py-3 text-body-medium text-on-surface',
                    col.align === 'right' && 'text-right tabular-nums',
                    col.align === 'center' && 'text-center'
                  )}
                >
                  {col.render ? col.render(row[col.key], row) : row[col.key]}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
      
      {/* Pagination */}
      {pagination && (
        <div className="p-4 border-t border-outline-variant flex items-center justify-between">
          <p className="text-body-small text-on-surface-variant">
            Showing {page * pageSize + 1}–{Math.min((page + 1) * pageSize, data.length)} of {data.length}
          </p>
          <div className="flex items-center gap-2">
            <button
              className="btn-outlined text-sm"
              disabled={page === 0}
              onClick={() => setPage(p => p - 1)}
              aria-label="Previous page"
            >
              <ChevronLeftIcon className="size-4" />
            </button>
            <button
              className="btn-outlined text-sm"
              disabled={(page + 1) * pageSize >= data.length}
              onClick={() => setPage(p => p + 1)}
              aria-label="Next page"
            >
              <ChevronRightIcon className="size-4" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
```

## Real-Time Dashboards

### WebSocket Integration
```tsx
const useRealtimeData = (channel, initialData) => {
  const [data, setData] = useState(initialData);
  const [connected, setConnected] = useState(false);
  
  useEffect(() => {
    const ws = new WebSocket(`${WS_URL}/${channel}`);
    
    ws.onopen = () => setConnected(true);
    ws.onclose = () => setConnected(false);
    ws.onmessage = (event) => {
      const update = JSON.parse(event.data);
      setData(prev => mergeUpdate(prev, update));
    };
    
    return () => ws.close();
  }, [channel]);
  
  return { data, connected };
};

// Animated value transitions
const AnimatedNumber = ({ value, duration = 1000 }) => {
  const [displayValue, setDisplayValue] = useState(value);
  const prevValueRef = useRef(value);
  
  useEffect(() => {
    if (value === prevValueRef.current) return;
    const start = prevValueRef.current;
    const end = value;
    const startTime = performance.now();
    
    const animate = (now) => {
      const progress = Math.min((now - startTime) / duration, 1);
      const eased = 1 - Math.pow(1 - progress, 3); // easeOutCubic
      setDisplayValue(start + (end - start) * eased);
      if (progress < 1) requestAnimationFrame(animate);
    };
    
    requestAnimationFrame(animate);
    prevValueRef.current = value;
  }, [value, duration]);
  
  return <span className="tabular-nums">{formatNumber(displayValue)}</span>;
};
```

## Empty & Loading States

### Skeleton Loading
```tsx
const DashboardSkeleton = () => (
  <div className="dashboard-grid">
    {/* KPI Row */}
    {[1,2,3,4].map(i => (
      <div key={i} className="kpi-card p-6 bg-surface rounded-xl border border-outline-variant animate-pulse">
        <div className="h-4 w-3/12 bg-surface-container rounded mb-4" />
        <div className="h-12 w-1/2 bg-surface-container rounded mb-3" />
        <div className="h-4 w-1/4 bg-surface-container rounded" />
      </div>
    ))}
    
    {/* Charts */}
    <div className="primary-chart p-6 bg-surface rounded-xl border border-outline-variant animate-pulse h-96">
      <div className="h-6 w-1/3 bg-surface-container rounded mb-6" />
      <div className="h-full bg-surface-container rounded" />
    </div>
    <div className="secondary-chart p-6 bg-surface rounded-xl border border-outline-variant animate-pulse h-96">
      <div className="h-6 w-1/3 bg-surface-container rounded mb-6" />
      <div className="h-full bg-surface-container rounded" />
    </div>
  </div>
);
```

### Empty State
```tsx
const EmptyState = ({ 
  title = 'No data available', 
  description, 
  action, 
  illustration 
}) => (
  <div className="flex flex-col items-center justify-center p-12 text-center bg-surface rounded-xl border border-outline-variant">
    {illustration && <div className="mb-6 text-on-surface-variant/50">{illustration}</div>}
    <h3 className="text-title-medium text-on-surface mb-2">{title}</h3>
    {description && <p className="text-body-medium text-on-surface-variant max-w-sm mb-6">{description}</p>}
    {action && <button className="btn-filled mt-2" onClick={action.onClick}>{action.label}</button>}
  </div>
);
```

## Theming for Dashboards

### Semantic Color Roles
```css
:root {
  /* Data visualization colors (categorical - colorblind safe) */
  --chart-1: #6750a4;  /* Primary */
  --chart-2: #006d77;  /* Teal */
  --chart-3: #8b5e3c;  /* Brown */
  --chart-4: #4a6fa5;  /* Blue */
  --chart-5: #7d5260;  /* Mauve */
  --chart-6: #5d6e3c;  /* Olive */
  --chart-7: #9d5c63;  /* Rose */
  --chart-8: #3d6b6b;  /* Cyan */
  
  /* Sequential (for heatmaps) */
  --chart-seq-1: #fef7ff;
  --chart-seq-2: #eaddff;
  --chart-seq-3: #d0bcff;
  --chart-seq-4: #b69df8;
  --chart-seq-5: #9a7ef0;
  --chart-seq-6: #7e5ce8;
  --chart-seq-7: #6750a4;
  --chart-seq-8: #4f378b;
  --chart-seq-9: #381e72;
  
  /* Diverging (for variance) */
  --chart-div-neg: #b3261e;
  --chart-div-mid: #fef7ff;
  --chart-div-pos: #2e7d32;
}
```

## Testing Dashboard Components
```ts
// Visual regression for charts
test('Line chart renders correctly', async ({ page }) => {
  await page.goto('/dashboard/sales');
  await page.waitForSelector('[role="img"]');
  const chart = page.locator('[role="img"]').first();
  await expect(chart).toHaveScreenshot('sales-trend-chart.png', {
    maxDiffPixels: 100, // Allow minor rendering differences
  });
});

// Data table accessibility
test('Data table is keyboard navigable', async ({ page }) => {
  await page.goto('/dashboard/users');
  await page.keyboard.press('Tab');
  await expect(page.locator('th:focus')).toBeVisible();
  await page.keyboard.press('Enter'); // Sort
  await expect(page.locator('[aria-sort="ascending"]')).toBeVisible();
});

// Responsive layout
test('Dashboard stacks on mobile', async ({ page }) => {
  await page.setViewportSize({ width: 375, height: 667 });
  await page.goto('/dashboard');
  const grid = page.locator('.dashboard-grid');
  const columns = await grid.evaluate(el => getComputedStyle(el).gridTemplateColumns);
  expect(columns).toBe('1fr'); // Single column
});
```