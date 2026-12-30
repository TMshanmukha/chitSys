import React from 'react';

export default function StatCard({
  title,
  value,
  subtitle,
  variant = 'default',
  className = '',
  onClick,
}) {
  const valueColors = {
    default: 'text-[#172033]',
    success: 'text-[#2463c7]',
    warning: 'text-[#172033]',
    danger: 'text-[#c34848]',
    indigo: 'text-[#2463c7]',
  };

  return (
    <div
      onClick={onClick}
      className={`cm-card min-w-0 max-w-full overflow-hidden ${
        onClick ? 'cursor-pointer hover:border-[#2463c7]' : ''
      } ${className}`}
    >
      <div className="text-[11px] font-semibold text-[#7d899d] break-words">
        {title}
      </div>
      <div className={`cm-metric break-words [overflow-wrap:anywhere] ${valueColors[variant] || valueColors.default}`}>
        {value}
      </div>
      {subtitle && (
        <div className="text-[11px] text-[#748096] mt-1 truncate">
          {subtitle}
        </div>
      )}
    </div>
  );
}
