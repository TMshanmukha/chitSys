import React from 'react';

export default function BigButton({
  children,
  onClick,
  variant = 'primary',
  disabled = false,
  className = '',
  type = 'button',
  icon: Icon,
}) {
  const base =
'min-h-[38px] px-4 py-2 rounded-[10px] font-bold text-xs sm:text-sm flex items-center justify-center gap-2 cursor-pointer select-none disabled:opacity-50 disabled:pointer-events-none';

  const variants = {
    primary: 'bg-[#2463c7] hover:bg-[#1d54af] text-white border border-[#2463c7]',
    success: 'bg-[#16845b] hover:bg-[#116f4c] text-white border border-[#16845b]',
    secondary: 'bg-[#f0f3f8] hover:bg-[#e8edf5] text-[#42516a] border border-[#e4e9f0]',
    danger: 'bg-[#fff0f0] hover:bg-[#ffe3e4] text-[#b43f48] border border-[#f7d6d8]',
  };

  return (
    <button
      type={type}
      onClick={onClick}
      disabled={disabled}
      className={`${base} ${variants[variant] || variants.primary} ${className}`}
    >
      {Icon && <Icon className="w-4 h-4 shrink-0" />}
      <span>{children}</span>
    </button>
  );
}
