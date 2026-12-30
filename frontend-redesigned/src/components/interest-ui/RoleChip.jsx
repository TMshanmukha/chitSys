import React from 'react';

export default function RoleChip({ role }) {
  const normalized = (role || 'AGENT').toUpperCase();

  const styles = {
    OWNER: 'bg-[#edf3ff] text-[#2463c7] border-[#cfe0fb]',
    MANAGER: 'bg-[#edf3ff] text-[#2463c7] border-[#cfe0fb]',
    AGENT: 'bg-[#f3f6fb] text-[#475569] border-[#e2e8f0]',
    VIEWER: 'bg-[#f3f6fb] text-[#64748b] border-[#e2e8f0]',
  };

  return (
    <span
      className={`px-2.5 py-0.5 rounded-lg text-xs font-extrabold border uppercase tracking-wider font-heading ${
        styles[normalized] || styles.AGENT
      }`}
    >
      {normalized}
    </span>
  );
}

