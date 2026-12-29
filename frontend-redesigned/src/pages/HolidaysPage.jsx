import React, { useState, useEffect, useMemo } from 'react';
import { useAuth } from '../context/AuthContext';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';

export default function HolidaysPage() {
  const { isAdmin } = useAuth();
  const [holidays, setHolidays] = useState([]);
  const [todayStatus, setTodayStatus] = useState(null);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  const [showAdd, setShowAdd] = useState(false);
  const [saving, setSaving] = useState(false);
  const [deleteTarget, setDeleteTarget] = useState(null);
  const [form, setForm] = useState({
    title: '',
    holiday_type: 'FESTIVAL',
    start_date: getServerYMD(),
    end_date: getServerYMD(),
    description: '',
  });

  const loadHolidays = async () => {
    try {
      const res = await api.get(isAdmin ? '/admin/holidays' : '/agent/holidays');
      if (res.data?.success) {
        setHolidays(res.data.data?.holidays || []);
        setTodayStatus(res.data.data?.todayStatus || null);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load company holidays.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadHolidays();
  }, [isAdmin]);

  useRealtimeSync(['holidays'], () => {
    loadHolidays();
  });

  const handleDeclareHoliday = async (e) => {
    e.preventDefault();
    setError('');
    setSaving(true);
    try {
      await api.post('/admin/holidays', {
        title: form.title.trim(),
        holiday_type: form.holiday_type,
        start_date: form.start_date,
        end_date: form.end_date || form.start_date,
        description: form.description?.trim() || null,
      });
      setSuccess('Holiday declared successfully.');
      setShowAdd(false);
      setForm({
        title: '',
        holiday_type: 'FESTIVAL',
        start_date: getServerYMD(),
        end_date: getServerYMD(),
        description: '',
      });
      await loadHolidays();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to declare holiday.'));
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (item) => {
    try {
      await api.delete(`/admin/holidays/${item.id}`);
      setDeleteTarget(null);
      setSuccess('Holiday removed.');
      await loadHolidays();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to delete holiday.'));
      setDeleteTarget(null);
    }
  };

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return holidays;
    return holidays.filter(
      (h) =>
        String(h.title || '').toLowerCase().includes(q) ||
        String(h.holiday_type || '').toLowerCase().includes(q) ||
        String(h.description || '').toLowerCase().includes(q)
    );
  }, [holidays, search]);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      {todayStatus?.isHoliday && (
        <div className="note">
          <b>Today is a holiday:</b> {todayStatus.reason || todayStatus.title}
        </div>
      )}

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Company holidays ({filtered.length})</h3>
            <div className="muted">Declared festival and weekly-off days</div>
          </div>
          {isAdmin && (
            <button type="button" onClick={() => { setError(''); setShowAdd(true); }}>
              + Declare holiday
            </button>
          )}
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search holiday title or note..."
          />
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Holiday</th>
                <th>Type</th>
                <th>Start date</th>
                <th>End date</th>
                <th>Description</th>
                {isAdmin && <th>Action</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={isAdmin ? 6 : 5} className="empty">Loading holidays...</td></tr>
              ) : filtered.length === 0 ? (
                <tr><td colSpan={isAdmin ? 6 : 5} className="empty">No holidays declared</td></tr>
              ) : (
                filtered.map((h) => (
                  <tr key={h.id}>
                    <td><b>{h.title}</b></td>
                    <td><span className="pill">{h.holiday_type || 'HOLIDAY'}</span></td>
                    <td>{formatDate(h.start_date || h.holiday_date)}</td>
                    <td>{formatDate(h.end_date || h.start_date || h.holiday_date)}</td>
                    <td>{h.description || '—'}</td>
                    {isAdmin && (
                      <td>
                        <button type="button" className="danger" onClick={() => setDeleteTarget(h)}>
                          Remove
                        </button>
                      </td>
                    )}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {showAdd && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowAdd(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowAdd(false)}>✕</button>
              <h2>Declare holiday</h2>
            <form onSubmit={handleDeclareHoliday}>
              <div className="formgrid">
                <div className="field">
                  <label>Holiday title *</label>
                  <input
                    required
                    value={form.title}
                    onChange={(e) => setForm({ ...form, title: e.target.value })}
                    placeholder="e.g. Sankranti"
                  />
                </div>
                <div className="field">
                  <label>Type *</label>
                  <select
                    value={form.holiday_type}
                    onChange={(e) => setForm({ ...form, holiday_type: e.target.value })}
                  >
                    <option value="FESTIVAL">Festival</option>
                    <option value="PUBLIC">Public Holiday</option>
                    <option value="COMPANY">Company Off</option>
                  </select>
                </div>
                <div className="field">
                  <label>Start date *</label>
                  <input
                    type="date"
                    required
                    value={form.start_date}
                    onChange={(e) => setForm({ ...form, start_date: e.target.value })}
                  />
                </div>
                <div className="field">
                  <label>End date *</label>
                  <input
                    type="date"
                    required
                    value={form.end_date}
                    onChange={(e) => setForm({ ...form, end_date: e.target.value })}
                  />
                </div>
                <div className="field full">
                  <label>Description</label>
                  <input
                    value={form.description}
                    onChange={(e) => setForm({ ...form, description: e.target.value })}
                    placeholder="Optional note"
                  />
                </div>
              </div>
              <div className="actions">
                <button type="submit" disabled={saving}>
                  {saving ? 'Saving...' : 'Declare holiday'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowAdd(false)}>Cancel</button>
              </div>
            </form>
            </div>
          </div>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        onConfirm={() => handleDelete(deleteTarget)}
        title="Remove Holiday"
        message={`Remove holiday "${deleteTarget?.title}"?`}
        confirmLabel="Remove"
        variant="danger"
      />
    </>
  );
}
