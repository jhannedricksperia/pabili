---
name: data-visualization
description: Data visualization best practices, chart selection, color systems, accessibility, and implementation patterns
---

# Data Visualization Skill

## Purpose
Comprehensive guide for creating effective, accessible, and beautiful data visualizations — from chart selection to implementation.

## Chart Selection Framework

### By Data Question
| Question | Primary Chart | Alternatives | Max Data Points |
|----------|---------------|--------------|-----------------|
| **Trend over time** | Line chart | Area, Sparkline | 500+ |
| **Change over time (discrete)** | Column chart | Bar (horizontal) | 50 |
| **Part to whole** | Donut/Pie | Stacked bar, Treemap | 7 slices |
| **Compare categories** | Horizontal bar | Lollipop, Dot plot | 20 |
| **Distribution** | Histogram | Box plot, Violin, Density | 1000+ |
| **Relationship (2 vars)** | Scatter plot | Bubble, Hexbin | 5000+ |
| **Relationship (3 vars)** | Bubble chart | Scatter + color/size | 200 |
| **Flow/Process** | Sankey | Funnel, Chord | 10 stages |
| **Hierarchy** | Treemap | Sunburst, Icicle | 50 nodes |
| **Geospatial** | Choropleth | Proportional symbol, Heatmap | 100 regions |
| **Single metric status** | KPI + Sparkline | Bullet chart, Gauge | 1 |

### By Data Type
| X Axis | Y Axis | Chart |
|--------|--------|-------|
| Time (continuous) | Quantitative | Line / Area |
| Time (discrete) | Quantitative | Column |
| Categorical | Quantitative | Bar (horizontal) |
| Categorical | Categorical | Heatmap |
| Quantitative | Quantitative | Scatter |
| Quantitative | Quantitative (3rd var) | Bubble |
| Geographic | Quantitative | Choropleth |

## Visual Design Principles

### Color Systems for Data Viz

#### Categorical (Qualitative) — Max 8-10 colors
```css
:root {
  /* Colorblind-safe categorical palette (Okabe-Ito + extensions) */
  --viz-cat-1: #0072B2;  /* Blue */
  --viz-cat-2: #D55E00;  /* Vermillion */
  --viz-cat-3: #009E73;  /* Bluish Green */
  --viz-cat-4: #CC79A7;  /* Reddish Purple */
  --viz-cat-5: #E69F00;  /* Orange */
  --viz-cat-6: #56B4E9;  /* Sky Blue */
  --viz-cat-7: #F0E442;  /* Yellow */
  --viz-cat-8: #000000;  /* Black */
  --viz-cat-9: #999999;  /* Gray */
  --viz-cat-10: #FFFFFF; /* White (with border) */
  
  /* Semantic overrides */
  --viz-positive: #2E7D32;
  --viz-negative: #C62828;
  --viz-neutral: #546E7A;
}
```

**Validation**: Test with [Coblis](https://www.color-blindness.com/coblis-color-blindness-simulator/) or Stark plugin.

#### Sequential (Ordered) — Single hue, varying lightness
```css
:root {
  /* Blue sequential (9 steps) */
  --viz-seq-1: #F7FBFF;
  --viz-seq-2: #DEEBF7;
  --viz-seq-3: #C6DBEF;
  --viz-seq-4: #9ECAE1;
  --viz-seq-5: #6BAED6;
  --viz-seq-6: #4292C6;
  --viz-seq-7: #2171B5;
  --viz-seq-8: #08519C;
  --viz-seq-9: #08306B;
  
  /* Viridis-like (perceptually uniform) */
  --viz-viridis-1: #FDE725;
  --viz-viridis-2: #B8DE29;
  --viz-viridis-3: #7AD151;
  --viz-viridis-4: #22A884;
  --viz-viridis-5: #2A788E;
  --viz-viridis-6: #31688E;
  --viz-viridis-7: #3B528B;
  --viz-viridis-8: #443983;
  --viz-viridis-9: #482878;
  --viz-viridis-10: #440154;
}
```

#### Diverging (Midpoint meaningful) — Two hues, neutral middle
```css
:root {
  /* Red-White-Green (for variance: negative → neutral → positive) */
  --viz-div-1: #B2182B;  /* Strong negative */
  --viz-div-2: #D6604D;
  --viz-div-3: #F4A582;
  --viz-div-4: #FDDBC7;
  --viz-div-5: #F7F7F7;  /* Neutral */
  --viz-div-6: #D1E5F0;
  --viz-div-7: #92C5DE;
  --viz-div-8: #4393C3;
  --viz-div-9: #2166AC;  /* Strong positive */
  
  /* Red-Green (avoid for colorblind — use Blue-Red or Purple-Green) */
  --viz-div-rg-neg: #C62828;
  --viz-div-rg-mid: #FFFFFF;
  --viz-div-rg-pos: #2E7D32;
}
```

### Typography for Charts
```css
:root {
  --viz-font-family: "Inter", "Roboto", system-ui, sans-serif;
  --viz-font-mono: "JetBrains Mono", "Fira Code", monospace;
  
  --viz-title-size: 16px;
  --viz-title-weight: 600;
  --viz-subtitle-size: 13px;
  --viz-subtitle-weight: 400;
  --viz-axis-label-size: 11px;
  --viz-axis-label-weight: 500;
  --viz-tick-size: 10px;
  --viz-tick-weight: 400;
  --viz-legend-size: 11px;
  --viz-tooltip-size: 12px;
  --viz-annotation-size: 11px;
  --viz-data-label-size: 11px;
  --viz-data-label-weight: 500;
}
```

### Spacing & Layout
```css
:root {
  --viz-margin-top: 24px;
  --viz-margin-right: 16px;
  --viz-margin-bottom: 40px;
  --viz-margin-left: 48px;
  --viz-padding-inner: 12px;
  --viz-gap-series: 8px;
  --viz-gap-facets: 16px;
}
```

## Accessibility Requirements

### WCAG 2.1 for Charts
- **1.4.1 Use of Color**: Never use color alone — add patterns, labels, shapes
- **1.4.3 Contrast**: 3:1 for chart elements (lines, bars, slices)
- **1.4.11 Non-text Contrast**: 3:1 for data points, gridlines
- **1.3.1 Info & Relationships**: Data table alternative for every chart
- **2.1.1 Keyboard**: Interactive charts fully keyboard navigable
- **2.4.7 Focus Visible**: Clear focus on data points
- **3.2.3 Consistent Navigation**: Same chart types = same interactions

### Implementation Checklist
```tsx
const AccessibleChart = ({ data, chartTitle, chartType, config }) => {
  const chartRef = useRef<HTMLElement>(null);
  const [focusedIndex, setFocusedIndex] = useState(-1);
  
  // 1. Text alternative (visually hidden table)
  const dataTable = (
    <table className="sr-only" aria-hidden="false">
      <caption>{chartTitle} - Data Table</caption>
      <thead>
        <tr>{config.columns.map(c => <th key={c.key} scope="col">{c.label}</th>)}</tr>
      </thead>
      <tbody>
        {data.map((row, i) => (
          <tr key={i}>
            {config.columns.map(c => <td key={c.key}>{c.format(row[c.key])}</td>)}
          </tr>
        ))}
      </tbody>
    </table>
  );
  
  // 2. Keyboard navigation
  const handleKeyDown = (e: KeyboardEvent) => {
    const maxIndex = data.length - 1;
    switch (e.key) {
      case 'ArrowRight':
      case 'ArrowDown':
        e.preventDefault();
        setFocusedIndex(i => Math.min(i + 1, maxIndex));
        break;
      case 'ArrowLeft':
      case 'ArrowUp':
        e.preventDefault();
        setFocusedIndex(i => Math.max(i - 1, 0));
        break;
      case 'Home':
        e.preventDefault();
        setFocusedIndex(0);
        break;
      case 'End':
        e.preventDefault();
        setFocusedIndex(maxIndex);
        break;
      case 'Enter':
      case ' ':
        e.preventDefault();
        // Show tooltip / select
        break;
      case 'Escape':
        setFocusedIndex(-1);
        break;
    }
  };
  
  // 3. ARIA
  return (
    <figure className="chart-container">
      <figcaption className="sr-only">{chartTitle}</figcaption>
      <div
        ref={chartRef}
        role="img"
        aria-label={chartTitle}
        aria-describedby="chart-desc"
        onKeyDown={handleKeyDown}
        tabIndex={0}
      >
        {/* Chart SVG/Canvas */}
        <ChartComponent 
          data={data} 
          focusedIndex={focusedIndex}
          {...config}
        />
      </div>
      <div id="chart-desc" className="sr-only">
        {generateChartDescription(data, chartType)}
      </div>
      {dataTable}
    </figure>
  );
};
```

## Chart Component Patterns

### Recharts Implementation (React)
```tsx
// LineChart with best practices
import {
  LineChart, Line, XAxis, YAxis, CartesianGrid,
  Tooltip, Legend, ResponsiveContainer, ReferenceLine
} from 'recharts';

const TrendLineChart = ({ 
  data, 
  xKey, 
  series, // [{ key, name, color, strokeDasharray? }]
  height = 300,
  showGrid = true,
  yDomain = ['auto', 'auto'],
}) => (
  <ResponsiveContainer width="100%" height={height}>
    <LineChart data={data} margin={{ top: 8, right: 16, left: 0, bottom: 0 }}>
      {showGrid && (
        <CartesianGrid 
          strokeDasharray="4 4" 
          stroke="var(--color-outline-variant)"
          vertical={false}
          horizontal={true}
        />
      )}
      
      <XAxis
        dataKey={xKey}
        tick={{ fontSize: 11, fill: 'var(--color-on-surface-variant)', fontFamily: 'var(--viz-font-family)' }}
        axisLine={{ stroke: 'var(--color-outline-variant)' }}
        tickLine={false}
        interval="preserveStartEnd"
        tickFormatter={config?.xFormatter}
      />
      
      <YAxis
        tick={{ fontSize: 11, fill: 'var(--color-on-surface-variant)', fontFamily: 'var(--viz-font-family)' }}
        axisLine={false}
        tickLine={false}
        tickFormatter={config?.yFormatter || formatCompactNumber}
        domain={yDomain}
        width={40}
      />
      
      <Tooltip
        content={<ChartTooltip />}
        wrapperStyle={{
          background: 'var(--color-surface-container)',
          border: '1px solid var(--color-outline-variant)',
          borderRadius: '12px',
          boxShadow: 'var(--shadow-3)',
          padding: '8px 12px',
        }}
        labelFormatter={config?.xFormatter}
      />
      
      <Legend
        wrapperStyle={{ paddingTop: 8, paddingBottom: 4 }}
        formatter={value => (
          <span style={{ fontFamily: 'var(--viz-font-family)', fontSize: 12 }}>{value}</span>
        )}
      />
      
      {series.map((s, i) => (
        <Line
          key={s.key}
          type="monotone"
          dataKey={s.key}
          name={s.name}
          stroke={s.color || `var(--viz-cat-${(i % 8) + 1})}`}
          strokeWidth={2}
          strokeDasharray={s.strokeDasharray}
          dot={false}
          activeDot={{ r: 6, strokeWidth: 2, fill: 'var(--color-background)' }}
          isAnimationActive={false}
          connectNulls={true}
        />
      ))}
      
      {config?.referenceLines?.map((line, i) => (
        <ReferenceLine key={i} {...line} />
      ))}
    </LineChart>
  </ResponsiveContainer>
);

// Custom Tooltip
const ChartTooltip = ({ active, payload, label }) => {
  if (!active) return null;
  
  return (
    <div className="chart-tooltip" style={{ fontFamily: 'var(--viz-font-family)' }}>
      <p className="tooltip-label" style={{ 
        fontSize: 12, 
        fontWeight: 500, 
        color: 'var(--color-on-surface-variant)',
        margin: '0 0 8px' 
      }}>
        {label}
      </p>
      {payload.map((entry, i) => (
        <div key={i} className="tooltip-row" style={{ 
          display: 'flex', 
          alignItems: 'center', 
          gap: 8, 
          marginBottom: 4,
          fontSize: 13 
        }}>
          <span 
            className="tooltip-color" 
            style={{ 
              width: 10, 
              height: 10, 
              borderRadius: 2, 
              backgroundColor: entry.color,
              flexShrink: 0 
            }} 
          />
          <span className="tooltip-name" style={{ color: 'var(--color-on-surface)' }}>
            {entry.name}:
          </span>
          <span className="tooltip-value" style={{ 
            marginLeft: 'auto', 
            fontWeight: 500, 
            fontFamily: 'var(--viz-font-mono)',
            color: 'var(--color-on-surface)' 
          }}>
            {entry.value !== null ? entry.payload[entry.dataKey] : '—'}
          </span>
        </div>
      ))}
    </div>
  );
};
```

### Bar Chart
```tsx
const BarChart = ({ data, xKey, yKeys, horizontal = true, height = 300 }) => (
  <ResponsiveContainer width="100%" height={height}>
    {horizontal ? (
      <BarChartHorizontal data={data} xKey={xKey} yKeys={yKeys} />
    ) : (
      <BarChartVertical data={data} xKey={xKey} yKeys={yKeys} />
    )}
  </ResponsiveContainer>
);

const BarChartHorizontal = ({ data, xKey, yKeys }) => (
  <BarChart data={data} layout="vertical" margin={{ top: 8, right: 16, left: 0, bottom: 0 }}>
    <CartesianGrid strokeDasharray="4 4" stroke="var(--color-outline-variant)" horizontal={false} vertical={true} />
    <XAxis type="number" axisLine={false} tickLine={false} tick={{ fill: 'var(--color-on-surface-variant)', fontSize: 11 }} tickFormatter={formatCompactNumber} />
    <YAxis dataKey={xKey} type="category" axisLine={{ stroke: 'var(--color-outline-variant)' }} tickLine={false} tick={{ fill: 'var(--color-on-surface)', fontSize: 12, fontWeight: 500 }} width={120} />
    <Tooltip content={<ChartTooltip />} />
    {yKeys.map((key, i) => (
      <Bar key={key} dataKey={key} name={key} fill={`var(--viz-cat-${(i % 8) + 1})`} radius={[0, 4, 4, 0]} maxBarSize={40} />
    ))}
  </BarChart>
);
```

### Donut/Pie Chart
```tsx
const DonutChart = ({ data, cx = '50%', cy = '50%', innerRadius = 60, outerRadius = 100 }) => (
  <div style={{ position: 'relative', width: '100%', height: 300 }}>
    <PieChart>
      <Pie
        data={data}
        cx={cx}
        cy={cy}
        innerRadius={innerRadius}
        outerRadius={outerRadius}
        paddingAngle={2}
        dataKey="value"
        nameKey="name"
        label={({ name, percent }) => `${name} ${(percent * 100).toFixed(0)}%`}
        labelLine={false}
        startAngle={90}
        endAngle={450}
      >
        {data.map((entry, i) => (
          <Cell key={entry.name} fill={`var(--viz-cat-${(i % 8) + 1})`} />
        ))}
      </Pie>
      <Tooltip content={<ChartTooltip />} />
    </PieChart>
    
    {/* Center label */}
    <div style={{
      position: 'absolute',
      top: '50%',
      left: '50%',
      transform: 'translate(-50%, -50%)',
      textAlign: 'center',
      pointerEvents: 'none',
    }}>
      <p style={{ fontSize: 24, fontWeight: 600, color: 'var(--color-on-surface)', margin: 0 }}>
        {data.reduce((sum, d) => sum + d.value, 0).toLocaleString()}
      </p>
      <p style={{ fontSize: 12, color: 'var(--color-on-surface-variant)', margin: 4 }}>Total</p>
    </div>
  </div>
);
```

## Advanced Patterns

### Small Multiples (Faceting)
```tsx
const SmallMultiples = ({ data, facetKey, chartComponent, columns = 3 }) => {
  const facets = useMemo(() => {
    const groups = new Map();
    data.forEach(d => {
      const key = d[facetKey];
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(d);
    });
    return Array.from(groups.entries()).map(([key, values]) => ({ key, values }));
  }, [data, facetKey]);
  
  return (
    <div style={{
      display: 'grid',
      gridTemplateColumns: `repeat(${columns}, 1fr)`,
      gap: '16px',
    }}>
      {facets.map(({ key, values }) => (
        <div key={key} className="facet-card">
          <h4 className="facet-title" style={{ fontSize: 12, fontWeight: 500, marginBottom: 8 }}>{key}</h4>
          <chartComponent data={values} height={200} showLegend={false} />
        </div>
      ))}
    </div>
  );
};
```

### Brushing & Linking
```tsx
const LinkedCharts = ({ data }) => {
  const [brushRange, setBrushRange] = useState<[number, number] | null>(null);
  
  const filteredData = useMemo(() => {
    if (!brushRange) return data;
    return data.filter(d => d.date >= brushRange[0] && d.date <= brushRange[1]);
  }, [data, brushRange]);
  
  return (
    <div className="space-y-6">
      <div>
        <h3 className="text-sm font-medium mb-2">Overview (brush to filter)</h3>
        <AreaChart 
          data={data} 
          height={80}
          brush={{ onChange: setBrushRange }}
          series={[{ key: 'value', color: 'var(--viz-cat-1)' }]}
        />
      </div>
      <div>
        <h3 className="text-sm font-medium mb-2">Detail</h3>
        <LineChart data={filteredData} height={300} series={[{ key: 'value', color: 'var(--viz-cat-1)' }]} />
      </div>
    </div>
  );
};
```

### Real-Time Streaming
```tsx
const StreamingChart = ({ maxPoints = 100, interval = 1000 }) => {
  const [data, setData] = useState<Point[]>([]);
  
  useEffect(() => {
    const ws = new WebSocket(STREAM_URL);
    ws.onmessage = (event) => {
      const point = JSON.parse(event.data);
      setData(prev => [...prev.slice(-maxPoints + 1), point]);
    };
    return () => ws.close();
  }, [maxPoints]);
  
  return <LineChart data={data} height={200} series={[{ key: 'value', color: 'var(--viz-cat-1)' }]} />;
};
```

## Export & Sharing

### Download as Image
```tsx
const useChartExport = (chartRef: RefObject<HTMLElement>) => {
  const exportAsPNG = async (filename = 'chart.png') => {
    if (!chartRef.current) return;
    const svg = chartRef.current.querySelector('svg');
    if (!svg) return;
    
    const serializer = new XMLSerializer();
    const svgString = serializer.serializeToString(svg);
    const blob = new Blob([svgString], { type: 'image/svg+xml' });
    const url = URL.createObjectURL(blob);
    
    const img = new Image();
    img.onload = () => {
      const canvas = document.createElement('canvas');
      canvas.width = img.width;
      canvas.height = img.height;
      const ctx = canvas.getContext('2d')!;
      ctx.drawImage(img, 0, 0);
      canvas.toBlob(blob => {
        const a = document.createElement('a');
        a.href = URL.createObjectURL(blob!);
        a.download = filename;
        a.click();
        URL.revokeObjectURL(a.href);
      }, 'image/png');
    };
    img.src = url;
  };
  
  const exportAsCSV = (data: any[], filename = 'data.csv') => {
    if (!data.length) return;
    const headers = Object.keys(data[0]);
    const rows = data.map(row => headers.map(h => JSON.stringify(row[h])).join(','));
    const csv = [headers.join(','), ...rows].join('\n');
    const blob = new Blob([csv], { type: 'text/csv' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    URL.revokeObjectURL(url);
  };
  
  return { exportAsPNG, exportAsCSV };
};
```

## Testing Visualizations

### Visual Regression
```ts
// tests/visual/line-chart.spec.ts
import { test, expect } from '@playwright/test';

test.describe('Line Chart Visual Regression', () => {
  const viewports = [
    { name: 'mobile', width: 375, height: 667 },
    { name: 'tablet', width: 768, height: 1024 },
    { name: 'desktop', width: 1440, height: 900 },
  ];
  
  viewports.forEach(vp => {
    test(`renders correctly on ${vp.name}`, async ({ page }) => {
      await page.setViewportSize({ width: vp.width, height: vp.height });
      await page.goto('/charts/line');
      await page.waitForSelector('.recharts-wrapper');
      
      await expect(page.locator('.recharts-wrapper')).toHaveScreenshot(
        `line-chart-${vp.name}.png`,
        { maxDiffPixels: 50 }
      );
    });
  });
  
  test('high contrast mode', async ({ page }) => {
    await page.emulateMedia({ colorScheme: 'dark', forcedColors: 'active' });
    await page.goto('/charts/line');
    await expect(page.locator('.recharts-wrapper')).toHaveScreenshot('line-chart-hc.png');
  });
});
```

### Data Accuracy Tests
```ts
// tests/unit/chart-data.test.ts
import { formatCompactNumber, calculatePercentChange, binData } from '@/utils/chart-helpers';

describe('Chart Helpers', () => {
  test('formatCompactNumber', () => {
    expect(formatCompactNumber(0)).toBe('0');
    expect(formatCompactNumber(999)).toBe('999');
    expect(formatCompactNumber(1000)).toBe('1K');
    expect(formatCompactNumber(1500)).toBe('1.5K');
    expect(formatCompactNumber(1000000)).toBe('1M');
    expect(formatCompactNumber(-500000)).toBe('-500K');
  });
  
  test('calculatePercentChange', () => {
    expect(calculatePercentChange(100, 150)).toBe(50);
    expect(calculatePercentChange(150, 100)).toBe(-33.33);
    expect(calculatePercentChange(0, 100)).toBe(Infinity);
  });
  
  test('binData creates correct histogram bins', () => {
    const data = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
    const bins = binData(data, 5); // 5 bins
    expect(bins).toHaveLength(5);
    expect(bins[0].range).toEqual([1, 3]);
    expect(bins[0].count).toBe(2);
  });
});
```

## Performance Optimization

### Virtualization for Large Datasets
```tsx
// For scatter plots with 10k+ points
import { useVirtual } from '@tanstack/react-virtual';

const VirtualizedScatter = ({ data, width, height }) => {
  const parentRef = useRef<HTMLDivElement>(null);
  
  const virtualizer = useVirtual({
    count: data.length,
    getScrollElement: () => parentRef.current,
    estimateSize: () => 1, // Each point is 1px
    overscan: 100,
  });
  
  const visibleData = virtualizer.getVirtualItems().map(v => data[v.index]);
  
  return (
    <svg ref={parentRef} width={width} height={height} style={{ overflow: 'auto' }}>
      {visibleData.map(point => (
        <circle
          key={point.id}
          cx={point.x}
          cy={point.y}
          r={2}
          fill="var(--viz-cat-1)"
        />
      ))}
    </svg>
  );
};
```

### Web Workers for Data Processing
```ts
// workers/data-processor.ts
self.onmessage = (e) => {
  const { type, payload } = e.data;
  
  switch (type) {
    case 'AGGREGATE':
      const result = aggregateData(payload.data, payload.config);
      self.postMessage({ type: 'AGGREGATE_RESULT', payload: result });
      break;
    case 'BIN':
      const bins = binData(payload.data, payload.binCount);
      self.postMessage({ type: 'BIN_RESULT', payload: bins });
      break;
  }
};

// Usage
const worker = new Worker(new URL('./workers/data-processor.ts', import.meta.url));
worker.postMessage({ type: 'AGGREGATE', payload: { data: hugeDataset, config } });
worker.onmessage = (e) => { if (e.data.type === 'AGGREGATE_RESULT') setData(e.data.payload); };
```

## Resources
- [Data Viz Color Palette Validator](https://projects.susielu.com/viz-palette)
- [ColorBrewer 2.0](https://colorbrewer2.org/)
- [Vega-Lite Examples](https://vega.github.io/vega-lite/examples/)
- [Observable Plot](https://observablehq.com/plot/)
- [WCAG for Data Viz](https://www.w3.org/WAI/GL/wiki/Data_Visualization_Accessibility)