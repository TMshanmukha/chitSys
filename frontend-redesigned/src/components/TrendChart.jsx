import React, { useId, useState } from 'react';

const money = (n) => {
  const num = Number(n || 0);
  const abs = Math.abs(num).toLocaleString('en-IN', { maximumFractionDigits: 2 });
  return num < 0 ? `-₹${abs}` : `₹${abs}`;
};

export default function TrendChart({
  title,
  labels = [],
  series = [],
  valueMode = 'sum', // 'latest' for cumulative balances, 'sum' for daily totals
  badgeText,
  subtext,
}) {
  const uid = useId().replace(/[^a-zA-Z0-9]/g, '');
  const [hoveredIdx, setHoveredIdx] = useState(null);

  if (!labels.length || !series.length) {
    return (
      <div className="panel" style={{ background: '#ffffff', border: '1px solid #e6eaf0', borderRadius: 16 }}>
        <h3 style={{ color: '#172033' }}>{title}</h3>
        <div className="empty">No transaction history available to draw the trend yet.</div>
      </div>
    );
  }

  const vals = series.flatMap((z) => z.values || []);
  let lo = Math.min(0, ...vals);
  let hi = Math.max(0, ...vals);
  if (hi === lo) hi = lo + 1;
  const pad = (hi - lo) * 0.16;
  lo -= pad;
  hi += pad;

  const x = (i) => 58 + i * (654 / Math.max(1, labels.length - 1));
  const y = (v) => 182 - ((v - lo) / (hi - lo)) * 132;

  const smoothPath = (pts) => {
    if (!pts.length) return '';
    if (pts.length === 1) return `M ${pts[0][0]} ${pts[0][1]}`;
    let d = `M ${pts[0][0]} ${pts[0][1]}`;
    for (let i = 0; i < pts.length - 1; i++) {
      const p0 = pts[i - 1] || pts[i];
      const p1 = pts[i];
      const p2 = pts[i + 1];
      const p3 = pts[i + 2] || p2;
      const cp1x = p1[0] + (p2[0] - p0[0]) / 6;
      const cp1y = p1[1] + (p2[1] - p0[1]) / 6;
      const cp2x = p2[0] - (p3[0] - p1[0]) / 6;
      const cp2y = p2[1] - (p3[1] - p1[1]) / 6;
      d += ` C ${cp1x} ${cp1y}, ${cp2x} ${cp2y}, ${p2[0]} ${p2[1]}`;
    }
    return d;
  };

  const colors = ['#2463c7', '#16845f', '#64748b'];
  const firstVals = series[0]?.values || [];
  const total = firstVals.reduce((a, b) => a + Number(b || 0), 0);
  const latest = firstVals[firstVals.length - 1] || 0;
  const headlineValue = valueMode === 'latest' ? latest : total;
  const primaryColor = series[0]?.color || colors[0];
  const baseLineY = y(lo);
  const zeroY = lo < 0 && hi > 0 ? y(0) : null;

  const areaPath = (pts) => {
    if (pts.length < 2) return '';
    return `${smoothPath(pts)} L ${pts[pts.length - 1][0]} ${baseLineY} L ${pts[0][0]} ${baseLineY} Z`;
  };

  const activePoint =
    hoveredIdx !== null && hoveredIdx >= 0 && hoveredIdx < labels.length
      ? {
          label: labels[hoveredIdx],
          value: firstVals[hoveredIdx] ?? 0,
        }
      : null;

  return (
    <div
      className="panel trend-panel"
      style={{
        background: '#ffffff',
        color: '#172033',
        border: '1px solid #e6eaf0',
        borderRadius: 16,
        overflow: 'hidden',
        padding: 0,
      }}
    >
      <div
        className="trend-top"
        style={{
          background: '#f8fafc',
          borderBottom: '1px solid #edf1f6',
          padding: '18px 22px 14px',
        }}
      >
        <div className="trend-stat">
          <span className="trend-kicker" style={{ color: '#64748b' }}>
            {title}
          </span>
          <strong style={{ color: '#172033' }}>
            {valueMode === 'latest' && headlineValue > 0 ? `+${money(headlineValue)}` : money(headlineValue)}
          </strong>
          <small style={{ color: '#748096' }}>
            {activePoint
              ? `${activePoint.label} · ${series[0]?.name || 'Balance'}: ${money(activePoint.value)}`
              : subtext ||
                (valueMode === 'latest'
                  ? `${labels.length} recorded entries · Current net position`
                  : `${labels.length} recorded days · Latest ${money(latest)}`)}
          </small>
        </div>
        <div className="trend-period">
          <span className="active">
            {badgeText || (valueMode === 'latest' ? 'Net Cash Position' : 'Daily Trend')}
          </span>
        </div>
      </div>

      <div className="trend-chart-area" style={{ background: '#ffffff', padding: '14px 18px 14px' }}>
        <div className="trend-legend" style={{ color: '#64748b' }}>
          {series.map((z, i) => (
            <span key={z.name}>
              <i style={{ background: z.color || colors[i % colors.length] }} />
              {z.name}
            </span>
          ))}
        </div>

        <div className="trend-scroll">
          <svg
            viewBox="0 0 760 234"
            role="img"
            aria-label={`${title} line chart`}
            preserveAspectRatio="none"
            onMouseLeave={() => setHoveredIdx(null)}
          >
            <defs>
              <linearGradient id={`${uid}area`} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor={primaryColor} stopOpacity="0.12" />
                <stop offset="100%" stopColor={primaryColor} stopOpacity="0.01" />
              </linearGradient>
            </defs>

            {[0, 1, 2, 3].map((i) => {
              const v = lo + ((hi - lo) * i) / 3;
              const yy = y(v);
              return (
                <g key={i}>
                  <line
                    x1="54"
                    y1={yy}
                    x2="726"
                    y2={yy}
                    stroke="#e6ecf5"
                    strokeDasharray="4 4"
                  />
                  <text x="48" y={yy + 4} textAnchor="end" fontSize="10" fill="#748096">
                    {Math.round(v).toLocaleString('en-IN')}
                  </text>
                </g>
              );
            })}

            {zeroY !== null && (
              <line
                x1="54"
                y1={zeroY}
                x2="726"
                y2={zeroY}
                stroke="#cbd5e1"
                strokeWidth="1"
              />
            )}

            {series.map((z, si) => {
              const pts = (z.values || []).map((v, i) => [x(i), y(v)]);
              const path = smoothPath(pts);
              const color = z.color || colors[si % colors.length];
              const isMain = si === 0;
              return (
                <g key={z.name}>
                  {isMain && pts.length > 1 && (
                    <path d={areaPath(pts)} fill={`url(#${uid}area)`} />
                  )}
                  <path
                    d={path}
                    fill="none"
                    stroke={color}
                    strokeWidth={isMain ? 2.6 : 2}
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    strokeDasharray={isMain ? undefined : '5 5'}
                    className="trend-line"
                  />
                  {isMain &&
                    pts.map((pt, i) => {
                      const isHovered = hoveredIdx === i;
                      return (
                        <g key={i}>
                          <circle
                            cx={pt[0]}
                            cy={pt[1]}
                            r={isHovered ? 6 : 4}
                            fill="#ffffff"
                            stroke={color}
                            strokeWidth={isHovered ? 2.8 : 2.2}
                            style={{ cursor: 'pointer' }}
                            onMouseEnter={() => setHoveredIdx(i)}
                          >
                            <title>{`${labels[i]}: ${money(z.values[i])}`}</title>
                          </circle>
                        </g>
                      );
                    })}
                </g>
              );
            })}

            {labels.map((l, i) => {
              const showTick =
                labels.length <= 7 ||
                i === 0 ||
                i === labels.length - 1 ||
                i % Math.ceil(labels.length / 6) === 0;
              if (!showTick) return null;
              return (
                <text key={i} x={x(i)} y="216" textAnchor="middle" fontSize="10" fill="#748096">
                  {l}
                </text>
              );
            })}
          </svg>
        </div>
      </div>
    </div>
  );
}
