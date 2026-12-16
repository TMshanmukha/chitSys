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
    default: 'text-[#1c2b44]',
    success: 'text-[#16845b]',
    warning: 'text-[#9e6811]',
    danger: 'text-[#c34848]',
    indigo: 'text-[#2463c7]',
  };

  return (
    <div
      onClick={onClick}
      className={`cm-card ${
        onClick ? 'cursor-pointer hover:border-[#2463c7]' : ''
      } ${className}`}
    >
      <div className="text-[11px] font-semibold text-[#7d899d]">
        {title}
      </div>
      <div className={`cm-metric ${valueColors[variant] || valueColors.default}`}>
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
