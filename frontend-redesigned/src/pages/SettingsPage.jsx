import React, { useState, useEffect } from 'react';
import api from '../api/client';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

const DEFAULT_CONFIG = {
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

export default function SettingsPage() {
  const [savedSuccess, setSavedSuccess] = useState(false);
  const [saving, setSaving] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [config, setConfig] = useState(() => {
    try {
      const saved = localStorage.getItem('chitfund_company_config');
      if (saved) return { ...DEFAULT_CONFIG, ...JSON.parse(saved) };
    } catch {}
    return DEFAULT_CONFIG;
  });

  useEffect(() => {
    let active = true;
    api
      .get('/admin/settings')
      .then((res) => {
        if (!active) return;
        if (res.data?.success && res.data?.data) {
          const merged = { ...DEFAULT_CONFIG, ...res.data.data };
          setConfig(merged);
          try {
            localStorage.setItem('chitfund_company_config', JSON.stringify(merged));
          } catch {}
        }
      })
      .catch(() => {
        // Fallback to cached local settings cleanly
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  const handleSave = async (e) => {
    e.preventDefault();
    setError('');
    setSavedSuccess(false);
    setSaving(true);
    try {
      const res = await api.put('/admin/settings', config);
      const saved = res.data?.data ? { ...DEFAULT_CONFIG, ...res.data.data } : config;
      setConfig(saved);
      try {
        localStorage.setItem('chitfund_company_config', JSON.stringify(saved));
      } catch {}
      setSavedSuccess(true);
      setTimeout(() => setSavedSuccess(false), 3000);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to save settings.'));
    } finally {
      setSaving(false);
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

      {error && (
        <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>
          {error}
        </div>
      )}

      {savedSuccess && (
        <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>
          Settings saved successfully.
        </div>
      )}

      <form onSubmit={handleSave}>
        <div className="formgrid">
          <div className="field">
            <label htmlFor="settingsCompanyName">Company name *</label>
            <input
              id="settingsCompanyName"
              required
              disabled={loading}
              value={config.companyName}
              onChange={(e) => setConfig({ ...config, companyName: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsBranch">Branch / office location</label>
            <input
              id="settingsBranch"
              disabled={loading}
              value={config.branchOffice}
              onChange={(e) => setConfig({ ...config, branchOffice: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsPhone">Contact phone</label>
            <input
              id="settingsPhone"
              disabled={loading}
              value={config.contactPhone}
              onChange={(e) => setConfig({ ...config, contactPhone: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsEmail">Support email</label>
            <input
              id="settingsEmail"
              type="email"
              disabled={loading}
              value={config.supportEmail}
              onChange={(e) => setConfig({ ...config, supportEmail: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsReg">Registration number</label>
            <input
              id="settingsReg"
              disabled={loading}
              value={config.registrationNumber}
              onChange={(e) => setConfig({ ...config, registrationNumber: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsCommission">Default commission %</label>
            <input
              id="settingsCommission"
              type="number"
              step="0.1"
              disabled={loading}
              value={config.defaultForemanCommission}
              onChange={(e) => setConfig({ ...config, defaultForemanCommission: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsMaxBid">Default max bid %</label>
            <input
              id="settingsMaxBid"
              type="number"
              step="0.1"
              disabled={loading}
              value={config.defaultMaxBidDiscount}
              onChange={(e) => setConfig({ ...config, defaultMaxBidDiscount: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsDailyDur">Default daily duration (periods)</label>
            <input
              id="settingsDailyDur"
              type="number"
              disabled={loading}
              value={config.defaultDailyDuration}
              onChange={(e) => setConfig({ ...config, defaultDailyDuration: e.target.value })}
            />
          </div>

          <div className="field">
            <label htmlFor="settingsMonthlyDur">Default monthly duration (periods)</label>
            <input
              id="settingsMonthlyDur"
              type="number"
              disabled={loading}
              value={config.defaultMonthlyDuration}
              onChange={(e) => setConfig({ ...config, defaultMonthlyDuration: e.target.value })}
            />
          </div>
        </div>

        <div className="actions" style={{ marginTop: 14 }}>
          <button type="submit" disabled={saving || loading}>
            {saving ? 'Saving...' : 'Save settings'}
          </button>
        </div>
      </form>
    </div>
  );
}
