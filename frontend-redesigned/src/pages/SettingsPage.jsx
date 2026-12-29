import React, { useState } from 'react';

export default function SettingsPage() {
  const [savedSuccess, setSavedSuccess] = useState(false);
  const [config, setConfig] = useState(() => {
    try {
      const saved = localStorage.getItem('chitfund_company_config');
      if (saved) return JSON.parse(saved);
    } catch {}
    return {
      companyName: 'ChitFund Pro Enterprise',
      branchOffice: 'Main Bazar Branch',
      contactPhone: '',
      supportEmail: '',
      registrationNumber: '',
      defaultForemanCommission: '5.0',
      defaultMaxBidDiscount: '35.0',
      defaultDailyDuration: '50',
      defaultMonthlyDuration: '20',
    };
  });

  const handleSave = (e) => {
    e.preventDefault();
    try {
      localStorage.setItem('chitfund_company_config', JSON.stringify(config));
      setSavedSuccess(true);
      setTimeout(() => setSavedSuccess(false), 3000);
    } catch (err) {
      console.error(err);
    }
  };

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Settings &amp; company profile</h3>
          <div className="muted">Configure branch details and default chit scheme rules</div>
        </div>
      </div>

      {savedSuccess && (
        <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>
          Settings saved successfully.
        </div>
      )}

      <form onSubmit={handleSave}>
        <div className="formgrid">
          <div className="field">
            <label>Company name *</label>
            <input
              required
              value={config.companyName}
              onChange={(e) => setConfig({ ...config, companyName: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Branch / office location</label>
            <input
              value={config.branchOffice}
              onChange={(e) => setConfig({ ...config, branchOffice: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Contact phone</label>
            <input
              value={config.contactPhone}
              onChange={(e) => setConfig({ ...config, contactPhone: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Registration number</label>
            <input
              value={config.registrationNumber}
              onChange={(e) => setConfig({ ...config, registrationNumber: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Default commission %</label>
            <input
              type="number"
              step="0.1"
              value={config.defaultForemanCommission}
              onChange={(e) => setConfig({ ...config, defaultForemanCommission: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Default max bid %</label>
            <input
              type="number"
              step="0.1"
              value={config.defaultMaxBidDiscount}
              onChange={(e) => setConfig({ ...config, defaultMaxBidDiscount: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Default daily duration (periods)</label>
            <input
              type="number"
              value={config.defaultDailyDuration}
              onChange={(e) => setConfig({ ...config, defaultDailyDuration: e.target.value })}
            />
          </div>

          <div className="field">
            <label>Default monthly duration (periods)</label>
            <input
              type="number"
              value={config.defaultMonthlyDuration}
              onChange={(e) => setConfig({ ...config, defaultMonthlyDuration: e.target.value })}
            />
          </div>
        </div>

        <div className="actions" style={{ marginTop: 14 }}>
          <button type="submit">Save settings</button>
        </div>
      </form>
    </div>
  );
}
