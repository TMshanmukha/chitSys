import React, { useId } from 'react';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function TrendChart({ title, labels = [], series = [] }) {
  const uid = useId().replace(/[^a-zA-Z0-9]/g, '');

  if (!labels.length || !series.length) {
    return (
      <div className="panel">
        <h3>{title}</h3>
        <div className="empty">No transaction history available to draw the trend yet.</div>
      </div>
    );
  }

  const vals = series.flatMap((z) => z.values || []);
  let lo = Math.min(0, ...vals);
  let hi = Math.max(0, ...vals);
  if (hi === lo) hi = lo + 1;
  const pad = (hi - lo) * 0.18;
  lo -= pad;
  hi += pad;

  const x = (i) => 54 + i * (660 / Math.max(1, labels.length - 1));
  const y = (v) => 184 - ((v - lo) / (hi - lo)) * 130;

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

  const colors = ['#16b9f2', '#a1adbf', '#8b7cff'];
  const firstVals = series[0]?.values || [];
  const total = firstVals.reduce((a, b) => a + Number(b || 0), 0);
  const latest = firstVals[firstVals.length - 1] || 0;

  return (
    <div className="panel trend-panel">
      <div className="trend-top">
        <div className="trend-stat">
          <span className="trend-kicker">{title}</span>
          <strong>{money(total)}</strong>
          <small>
            {labels.length} recorded points · Latest {money(latest)}
          </small>
        </div>
        <div className="trend-period">
          <span className="active">OVERVIEW</span>
          <span>LIVE TREND</span>
        </div>
      </div>

      <div className="trend-chart-area">
        <div className="trend-legend">
          {series.map((z, i) => (
            <span key={z.name}>
              <i style={{ background: z.color || colors[i % colors.length] }} />
              {z.name}
            </span>
          ))}
        </div>

        <div className="trend-scroll">
          <svg viewBox="0 0 760 236" role="img" aria-label={`${title} line chart`} preserveAspectRatio="none">
            <defs>
              <filter id={`${uid}glow`} x="-30%" y="-30%" width="160%" height="160%">
                <feGaussianBlur stdDeviation="4" result="blur" />
                <feMerge>
                  <feMergeNode in="blur" />
                  <feMergeNode in="SourceGraphic" />
                </feMerge>
              </filter>
            </defs>

            {[0, 1, 2, 3].map((i) => {
              const v = lo + ((hi - lo) * i) / 3;
              const yy = y(v);
              return (
                <g key={i}>
                  <line
                    x1="48"
                    y1={yy}
                    x2="728"
                    y2={yy}
                    stroke="#ffffff"
                    strokeOpacity="0.075"
                    strokeDasharray="3 7"
                  />
                  <text x="42" y={yy + 4} textAnchor="end" fontSize="10" fill="#8793a5">
                    {Math.round(v).toLocaleString('en-IN')}
                  </text>
                </g>
              );
            })}

            {series.map((z, si) => {
              const pts = (z.values || []).map((v, i) => [x(i), y(v)]);
              const path = smoothPath(pts);
              const color = z.color || colors[si % colors.length];
              const isMain = si === 0;
              return (
                <g key={z.name}>
                  <path
                    d={path}
                    fill="none"
                    stroke={color}
                    strokeWidth={isMain ? 4 : 2.4}
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    filter={isMain ? `url(#${uid}glow)` : undefined}
                    strokeDasharray={isMain ? undefined : '3 7'}
                    className="trend-line"
                    style={{ animationDelay: `${si * 0.16}s` }}
                  />
                  {isMain &&
                    pts.map((pt, i) => (
                      <circle
                        key={i}
                        cx={pt[0]}
                        cy={pt[1]}
                        r="3.4"
                        fill="#07121f"
                        stroke={color}
                        strokeWidth="2"
                      >
                        <title>{`${labels[i]}: ${money(z.values[i])}`}</title>
                      </circle>
                    ))}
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
                <text key={i} x={x(i)} y="218" textAnchor="middle" fontSize="10" fill="#8998aa">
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
