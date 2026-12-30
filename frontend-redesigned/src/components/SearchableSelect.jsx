import React, { useState, useEffect, useRef, useMemo } from 'react';

/**
 * Clean, calm type-to-filter combobox matching `.field input` in chit-reference.css.
 * Works smoothly for 100+ items: typing one or more letters shows matching results to pick.
 */
export default function SearchableSelect({
  options = [],
  value = '',
  onChange,
  placeholder = 'Type name or phone to search...',
  emptyMessage = 'No matching member found',
  disabled = false,
}) {
  const containerRef = useRef(null);
  const inputRef = useRef(null);
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState('');

  const selectedOption = useMemo(
    () => options.find((opt) => String(opt.value) === String(value)) || null,
    [options, value]
  );

  // Sync displayed text whenever external value changes cleanly
  useEffect(() => {
    if (!open) {
      setQuery(selectedOption ? selectedOption.label : '');
    }
  }, [selectedOption, open]);

  useEffect(() => {
    const handleOutside = (e) => {
      if (containerRef.current && !containerRef.current.contains(e.target)) {
        setOpen(false);
        setQuery(selectedOption ? selectedOption.label : '');
      }
    };
    document.addEventListener('mousedown', handleOutside);
    document.addEventListener('touchstart', handleOutside);
    return () => {
      document.removeEventListener('mousedown', handleOutside);
      document.removeEventListener('touchstart', handleOutside);
    };
  }, [selectedOption]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    // If the input currently matches the already-selected label and user just opened it, show all options
    if (!q || (selectedOption && q === selectedOption.label.toLowerCase())) {
      return options;
    }
    return options.filter(
      (opt) =>
        String(opt.label || '').toLowerCase().includes(q) ||
        String(opt.sublabel || '').toLowerCase().includes(q)
    );
  }, [options, query, selectedOption]);

  const handleSelect = (opt) => {
    setQuery(opt.label);
    setOpen(false);
    if (onChange) onChange(String(opt.value));
  };

  const handleClear = (e) => {
    e.stopPropagation();
    setQuery('');
    if (onChange) onChange('');
    setOpen(true);
    inputRef.current?.focus();
  };

  return (
    <div ref={containerRef} style={{ position: 'relative', width: '100%' }}>
      <div style={{ position: 'relative', display: 'flex', alignItems: 'center' }}>
        <input
          ref={inputRef}
          type="text"
          disabled={disabled}
          value={query}
          placeholder={placeholder}
          autoComplete="off"
          onFocus={() => {
            if (!disabled) setOpen(true);
          }}
          onChange={(e) => {
            const next = e.target.value;
            setQuery(next);
            setOpen(true);
            if (!next.trim() && value && onChange) {
              onChange('');
            }
          }}
          onKeyDown={(e) => {
            if (e.key === 'Escape') {
              setOpen(false);
              setQuery(selectedOption ? selectedOption.label : '');
              inputRef.current?.blur();
            }
          }}
          style={{ paddingRight: (value || query) && !disabled ? 32 : 12 }}
        />

        {(value || query) && !disabled && (
          <button
            type="button"
            onClick={handleClear}
            title="Clear selection"
            className="bg-transparent text-[#748096] hover:text-[#172033]"
            style={{
              position: 'absolute',
              right: 8,
              padding: '2px 6px',
              minHeight: 0,
              boxShadow: 'none',
              borderRadius: 6,
              fontSize: 13,
              lineHeight: 1,
            }}
          >
            ✕
          </button>
        )}
      </div>

      {open && !disabled && (
        <div
          role="listbox"
          style={{
            position: 'absolute',
            top: 'calc(100% + 4px)',
            left: 0,
            right: 0,
            zIndex: 60,
            maxHeight: 220,
            overflowY: 'auto',
            background: '#ffffff',
            border: '1px solid #dce4ef',
            borderRadius: 11,
            boxShadow: '0 14px 32px rgba(18, 30, 49, 0.12)',
            padding: 4,
          }}
        >
          {filtered.length === 0 ? (
            <div style={{ padding: '10px 12px', fontSize: 12, color: '#8290a5', textAlign: 'center' }}>
              {emptyMessage}
            </div>
          ) : (
            filtered.map((opt) => {
              const active = String(opt.value) === String(value);
              return (
                <div
                  key={opt.value}
                  role="option"
                  aria-selected={active}
                  onMouseDown={(e) => {
                    e.preventDefault();
                    handleSelect(opt);
                  }}
                  style={{
                    padding: '8px 11px',
                    borderRadius: 8,
                    cursor: 'pointer',
                    background: active ? '#edf3ff' : 'transparent',
                    color: active ? '#2463c7' : '#172033',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 8,
                    fontSize: 13,
                  }}
                  onMouseEnter={(e) => {
                    if (!active) e.currentTarget.style.background = '#f5f7fb';
                  }}
                  onMouseLeave={(e) => {
                    if (!active) e.currentTarget.style.background = 'transparent';
                  }}
                >
                  <span style={{ fontWeight: active ? 700 : 600 }}>{opt.label}</span>
                  {opt.sublabel && (
                    <span style={{ fontSize: 11, color: '#748096' }}>{opt.sublabel}</span>
                  )}
                </div>
              );
            })
          )}
        </div>
      )}
    </div>
  );
}
