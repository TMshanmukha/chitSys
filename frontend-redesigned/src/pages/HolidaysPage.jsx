import React, { useState, useEffect, useMemo } from 'react';
import { CalendarDays, ChevronLeft, ChevronRight, RotateCcw } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerDate, getServerYMD, ymd, onServerTimeSync } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';
import Pagination, { usePagination } from '../components/Pagination';

export default function HolidaysPage() {
  const { user, isAdmin } = useAuth();
  const [holidays, setHolidays] = useState([]);
  const [leaves, setLeaves] = useState([]);
  const [agents, setAgents] = useState([]);
  const [todayStatus, setTodayStatus] = useState(null);
  const [todayYmd, setTodayYmd] = useState(getServerYMD());
  const [month, setMonth] = useState(getServerDate());

  // Filters
  const [selectedAgentId, setSelectedAgentId] = useState('ALL');
  const [calendarScope, setCalendarScope] = useState('ALL'); // 'ALL' | 'HOLIDAYS' | 'LEAVES'
  const [selectedDate, setSelectedDate] = useState('');
  const [rosterSearch, setRosterSearch] = useState('');
  const [search, setSearch] = useState('');

  const [loading, setLoading] = useState(true);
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

  useEffect(() => {
    return onServerTimeSync(() => {
      setTodayYmd(getServerYMD());
    });
  }, []);

  const loadData = async () => {
    try {
      const reqs = [
        api.get(isAdmin ? '/admin/holidays' : '/agent/holidays'),
        api.get(isAdmin ? '/admin/leaves' : '/agent/leaves').catch(() => ({ data: { leaves: [] } })),
      ];
      if (isAdmin) {
        reqs.push(api.get('/admin/agents?role=ALL').catch(() => ({ data: { data: [] } })));
      }
      const [holRes, leaveRes, agentRes] = await Promise.all(reqs);
      if (holRes.data?.success) {
        setHolidays(holRes.data.data?.holidays || []);
        setTodayStatus(holRes.data.data?.todayStatus || null);
      }
      setLeaves(leaveRes?.data?.leaves || []);
      if (agentRes?.data?.success) {
        setAgents((agentRes.data.data || []).filter((u) => u.role === 'COLLECTION_AGENT'));
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load holidays and agent calendar.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, [isAdmin]);

  useRealtimeSync(['holidays', 'leaves', 'agents'], () => {
    loadData();
  });

  const handleDeclareHoliday = async (e) => {
    e.preventDefault();
    setError('');
    setSuccess('');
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
      await loadData();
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
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to delete holiday.'));
      setDeleteTarget(null);
    }
  };

  const days = useMemo(() => {
    const first = new Date(month.getFullYear(), month.getMonth(), 1);
    const last = new Date(month.getFullYear(), month.getMonth() + 1, 0);
    return [
      ...Array(first.getDay()).fill(null),
      ...Array.from({ length: last.getDate() }, (_, i) => ymd(new Date(month.getFullYear(), month.getMonth(), i + 1))),
    ];
  }, [month]);

  const monthPrefix = useMemo(() => {
    return `${month.getFullYear()}-${String(month.getMonth() + 1).padStart(2, '0')}`;
  }, [month]);

  const selectedAgent = useMemo(() => {
    if (!isAdmin) return user;
    if (selectedAgentId === 'ALL') return null;
    return agents.find((a) => String(a.id) === String(selectedAgentId)) || null;
  }, [isAdmin, selectedAgentId, agents, user]);

  const joiningDate = useMemo(() => {
    if (selectedAgent?.created_at) return String(selectedAgent.created_at).slice(0, 10);
    return null;
  }, [selectedAgent]);

  // Filter leaves by selected agent (unless viewing All Agents) and active status (Approved/Pending)
  const scopedLeaves = useMemo(() => {
    return leaves.filter((l) => {
      if (String(l.status).toUpperCase() === 'REJECTED') return false;
      if (isAdmin && selectedAgentId !== 'ALL' && String(l.agent_id) !== String(selectedAgentId)) {
        return false;
      }
      return true;
    });
  }, [leaves, isAdmin, selectedAgentId]);

  const monthLeaves = useMemo(() => {
    return scopedLeaves
      .filter((l) => String(l.leave_date).slice(0, 7) === monthPrefix)
      .sort((a, b) => String(a.leave_date).localeCompare(String(b.leave_date)));
  }, [scopedLeaves, monthPrefix]);

  const dateRosterLeaves = useMemo(() => {
    const base = !selectedDate
      ? monthLeaves
      : scopedLeaves.filter((l) => String(l.leave_date).slice(0, 10) === selectedDate);
    const q = rosterSearch.trim().toLowerCase();
    if (!q) return base;
    return base.filter(
      (l) =>
        String(l.agent_name || '').toLowerCase().includes(q) ||
        String(l.reason || '').toLowerCase().includes(q) ||
        String(formatDate(l.leave_date) || '').toLowerCase().includes(q)
    );
  }, [selectedDate, monthLeaves, scopedLeaves, rosterSearch]);

  const filteredHolidays = useMemo(() => {
    const q = search.trim().toLowerCase();
    return holidays.filter((h) => {
      if (!q) return true;
      return (
        String(h.title || '').toLowerCase().includes(q) ||
        String(h.holiday_type || '').toLowerCase().includes(q) ||
        String(h.description || '').toLowerCase().includes(q)
      );
    });
  }, [holidays, search]);

  const rosterLeavesPg = usePagination(dateRosterLeaves, 8, `${selectedDate}|${rosterSearch}`);
  const holidaysPg = usePagination(filteredHolidays, 10, search);

  const resetFilters = () => {
    setSelectedAgentId('ALL');
    setCalendarScope('ALL');
    setSelectedDate('');
    setMonth(getServerDate());
  };

  return (
    <>
      {error && (
        <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>
          {error}
        </div>
      )}
      {success && (
        <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>
          {success}
        </div>
      )}

      {/* Concise Top Summary Cards */}
      <div className="cards">
        <div className="card">
          <span className="card-scope">Policy</span>
          <small>Weekly Off</small>
          <div className="metric" style={{ fontSize: 20 }}>Every Tuesday</div>
        </div>
        <div className="card">
          <span className="card-scope today">Today</span>
          <small>Today&apos;s Status</small>
          <div className="metric" style={{ fontSize: 20, color: todayStatus?.isHoliday ? '#2463c7' : '#16845b' }}>
            {todayStatus?.isHoliday ? todayStatus.title : 'Working Day'}
          </div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Declared Holidays</small>
          <div className="metric">{holidays.length}</div>
        </div>
        <div className="card">
          <span className="card-scope">Month</span>
          <small>{selectedAgent ? `${selectedAgent.full_name} Off Days` : 'Agent Leaves'}</small>
          <div className="metric">{monthLeaves.length}</div>
        </div>
      </div>

      {/* Filter Bar + Declare Holiday Action */}
      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Holidays &amp; Agent Calendar</h3>
            <div className="muted">See company holidays, weekly Tuesday offs, and which agents are off by date</div>
          </div>
          <div className="actions">
            <button
              type="button"
              className="secondary"
              onClick={resetFilters}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
            >
              <RotateCcw className="w-3.5 h-3.5" />
              <span>Reset Filters</span>
            </button>
            {isAdmin && (
              <button type="button" onClick={() => { setError(''); setShowAdd(true); }}>
                + Declare holiday
              </button>
            )}
          </div>
        </div>

        <div className="formgrid" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 12 }}>
          {isAdmin && (
            <div className="field">
              <label>Filter by Agent</label>
              <select
                aria-label="Filter by Agent"
                value={selectedAgentId}
                onChange={(e) => {
                  setSelectedAgentId(e.target.value);
                  setSelectedDate('');
                }}
              >
                <option value="ALL">All Field Agents</option>
                {agents.map((a) => (
                  <option key={a.id} value={a.id}>
                    {a.full_name}
                  </option>
                ))}
              </select>
            </div>
          )}

          <div className="field">
            <label>Calendar View</label>
            <select aria-label="Calendar View" value={calendarScope} onChange={(e) => setCalendarScope(e.target.value)}>
              <option value="ALL">Holidays + Agent Leaves</option>
              <option value="HOLIDAYS">Holidays &amp; Tuesday Off Only</option>
              <option value="LEAVES">Agent Leaves Only</option>
            </select>
          </div>

          <div className="field">
            <label>Month / Year</label>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              <button
                type="button"
                className="secondary"
                aria-label="Previous month"
                onClick={() => {
                  setMonth(new Date(month.getFullYear(), month.getMonth() - 1, 1));
                  setSelectedDate('');
                }}
                style={{ padding: '9px 11px' }}
              >
                <ChevronLeft className="w-4 h-4" />
              </button>
              <div
                style={{
                  flex: 1,
                  textAlign: 'center',
                  padding: '9px 12px',
                  border: '1px solid #dfe5ee',
                  borderRadius: 10,
                  background: '#ffffff',
                  fontWeight: 700,
                  fontSize: 13,
                  color: '#172033',
                }}
              >
                {month.toLocaleDateString(undefined, { month: 'short', year: 'numeric' })}
              </div>
              <button
                type="button"
                className="secondary"
                aria-label="Next month"
                onClick={() => {
                  setMonth(new Date(month.getFullYear(), month.getMonth() + 1, 1));
                  setSelectedDate('');
                }}
                style={{ padding: '9px 11px' }}
              >
                <ChevronRight className="w-4 h-4" />
              </button>
              <button
                type="button"
                onClick={() => {
                  setMonth(getServerDate());
                  setSelectedDate('');
                }}
                style={{ padding: '9px 14px' }}
              >
                Today
              </button>
            </div>
          </div>
        </div>
      </div>

      {/* Calendar + Agent Leave Roster Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-[1.28fr_.72fr] gap-4 items-start">
        {/* Left: Monthly Calendar */}
        <div className="panel" style={{ margin: 0 }}>
          <div className="panelhead">
            <button
              type="button"
              className="secondary"
              aria-label="Previous month"
              onClick={() => setMonth(new Date(month.getFullYear(), month.getMonth() - 1, 1))}
              style={{ padding: '8px 10px' }}
            >
              <ChevronLeft className="w-4 h-4" />
            </button>

            <div style={{ textAlign: 'center' }}>
              <h3 style={{ display: 'inline-flex', alignItems: 'center', gap: 8, margin: 0 }}>
                <CalendarDays className="w-4 h-4 text-[#2463c7]" />
                <span>
                  {month.toLocaleDateString(undefined, { month: 'long', year: 'numeric' })}
                  {selectedAgent ? ` · ${selectedAgent.full_name}` : ''}
                </span>
              </h3>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'center',
                  alignItems: 'center',
                  gap: 14,
                  marginTop: 6,
                  fontSize: 11,
                  color: '#748096',
                  fontWeight: 600,
                }}
              >
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                  <span style={{ width: 7, height: 7, borderRadius: '50%', background: '#2463c7' }} />
                  Holiday / Tue Off
                </span>
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                  <span style={{ width: 7, height: 7, borderRadius: '50%', background: '#172033' }} />
                  Agent Leave
                </span>
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                  <span style={{ width: 7, height: 7, borderRadius: '50%', border: '1.5px solid #9aa5b5' }} />
                  Working
                </span>
              </div>
            </div>

            <button
              type="button"
              className="secondary"
              aria-label="Next month"
              onClick={() => setMonth(new Date(month.getFullYear(), month.getMonth() + 1, 1))}
              style={{ padding: '8px 10px' }}
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>

          <div className="grid grid-cols-7 text-center text-[10px] font-bold uppercase text-[#748096] mb-2">
            {['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'].map((d) => (
              <div key={d} className="py-1">{d}</div>
            ))}
          </div>

          <div className="grid grid-cols-7 gap-1.5">
            {days.map((date, idx) => {
              if (!date) return <div key={`b-${idx}`} className="h-16 sm:h-[74px]" />;

              const [y, mStr, dStr] = date.split('-').map(Number);
              const isTuesday = new Date(y, mStr - 1, dStr).getDay() === 2;
              const declaredHoliday = holidays.find((h) => String(h.holiday_date).slice(0, 10) === date);
              const dayLeaves = scopedLeaves.filter((l) => String(l.leave_date).slice(0, 10) === date);

              const showHoliday = calendarScope !== 'LEAVES' && (isTuesday || Boolean(declaredHoliday));
              const showLeave = calendarScope !== 'HOLIDAYS' && dayLeaves.length > 0;

              const isToday = date === todayYmd;
              const isSelected = selectedDate === date;
              const isBeforeJoining = Boolean(joiningDate) && date < joiningDate;
              const isFuture = date > todayYmd;

              let borderStyle = isSelected
                ? '2px solid #2463c7'
                : isToday
                ? '1.5px solid #2463c7'
                : '1px solid #e7ebf2';
              let bgStyle = isSelected ? '#f4f8ff' : '#ffffff';
              let dotColor = null;
              let badge = null;

              if (showLeave) {
                const approvedCount = dayLeaves.filter((l) => l.status === 'APPROVED').length;
                const firstAgentName = (dayLeaves[0]?.agent_name || 'Agent').split(' ')[0];
                bgStyle = isSelected ? '#eef4ff' : '#f8f9fb';
                dotColor = approvedCount > 0 ? '#172033' : '#2463c7';
                badge = (
                  <span
                    style={{
                      display: 'block',
                      width: '100%',
                      textAlign: 'center',
                      padding: '2px 4px',
                      borderRadius: 6,
                      background: approvedCount > 0 ? '#172033' : '#edf3ff',
                      color: approvedCount > 0 ? '#ffffff' : '#2463c7',
                      fontSize: 10,
                      fontWeight: 700,
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      whiteSpace: 'nowrap',
                    }}
                  >
                    {selectedAgent
                      ? approvedCount > 0
                        ? 'Leave'
                        : 'Pending'
                      : dayLeaves.length === 1
                      ? `${firstAgentName} Off`
                      : `${dayLeaves.length} Off`}
                  </span>
                );
              } else if (showHoliday && isTuesday) {
                bgStyle = isSelected ? '#eef4ff' : '#f8fbff';
                dotColor = '#2463c7';
                badge = (
                  <span
                    style={{
                      display: 'block',
                      width: '100%',
                      textAlign: 'center',
                      padding: '2px 4px',
                      borderRadius: 6,
                      background: '#edf3ff',
                      color: '#2463c7',
                      fontSize: 10,
                      fontWeight: 700,
                    }}
                  >
                    Tue Off
                  </span>
                );
              } else if (showHoliday && declaredHoliday) {
                bgStyle = isSelected ? '#eef4ff' : '#f8fbff';
                dotColor = '#2463c7';
                badge = (
                  <span
                    style={{
                      display: 'block',
                      width: '100%',
                      textAlign: 'center',
                      padding: '2px 4px',
                      borderRadius: 6,
                      background: '#edf3ff',
                      color: '#2463c7',
                      fontSize: 10,
                      fontWeight: 700,
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      whiteSpace: 'nowrap',
                    }}
                    title={declaredHoliday.title}
                  >
                    {declaredHoliday.title}
                  </span>
                );
              } else if (isBeforeJoining) {
                bgStyle = '#fafbfc';
                badge = (
                  <span style={{ display: 'block', width: '100%', textAlign: 'center', fontSize: 10, color: '#9aa5b5' }}>
                    —
                  </span>
                );
              } else if (isToday) {
                badge = (
                  <span style={{ display: 'block', width: '100%', textAlign: 'center', fontSize: 10, fontWeight: 700, color: '#2463c7' }}>
                    Today
                  </span>
                );
              } else if (!isFuture && selectedAgent) {
                badge = (
                  <span style={{ display: 'block', width: '100%', textAlign: 'center', fontSize: 10, fontWeight: 600, color: '#748096' }}>
                    Worked
                  </span>
                );
              } else {
                badge = (
                  <span style={{ display: 'block', width: '100%', textAlign: 'center', fontSize: 10, fontWeight: 500, color: '#748096' }}>
                    Working
                  </span>
                );
              }

              return (
                <div
                  key={date}
                  onClick={() => setSelectedDate((prev) => (prev === date ? '' : date))}
                  style={{
                    height: 74,
                    borderRadius: 12,
                    border: borderStyle,
                    background: bgStyle,
                    padding: '7px 8px',
                    display: 'flex',
                    flexDirection: 'column',
                    justifyContent: 'space-between',
                    cursor: 'pointer',
                  }}
                  title={
                    [
                      isTuesday ? 'Tuesday Weekly Off' : null,
                      declaredHoliday ? `Holiday: ${declaredHoliday.title}` : null,
                      ...dayLeaves.map((l) => `${l.agent_name || 'Agent'}: ${l.status}`),
                    ]
                      .filter(Boolean)
                      .join(' · ') || date
                  }
                >
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                    <span style={{ fontSize: 12, fontWeight: 700, color: isBeforeJoining ? '#9aa5b5' : '#172033' }}>
                      {Number(date.slice(-2))}
                    </span>
                    {dotColor && <span style={{ width: 6, height: 6, borderRadius: '50%', background: dotColor }} />}
                  </div>
                  <div>{badge}</div>
                </div>
              );
            })}
          </div>
        </div>

        {/* Right: Agents Off Roster (filtered by Month, Agent, or clicked Date) */}
        <div className="panel" style={{ margin: 0 }}>
          <div className="panelhead">
            <div>
              <h3>
                {selectedDate
                  ? `Schedule · ${formatDate(selectedDate)}`
                  : selectedAgent
                  ? `${selectedAgent.full_name} · Off Dates`
                  : 'Agents Off by Date'}
              </h3>
              <div className="muted">
                {selectedDate
                  ? 'Click the date again to show the full month'
                  : 'Click any date on the calendar to inspect that day'}
              </div>
            </div>
            {selectedDate && (
              <button type="button" className="secondary" onClick={() => setSelectedDate('')}>
                Show month
              </button>
            )}
          </div>

          <div className="cm-panel-search" style={{ marginBottom: 10 }}>
            <input
              type="search"
              value={rosterSearch}
              onChange={(e) => setRosterSearch(e.target.value)}
              placeholder="Search agent or reason..."
              style={{ width: '100%' }}
            />
          </div>

          {selectedDate && (
            <div style={{ marginBottom: 12 }}>
              {(() => {
                const [yy, mm, dd] = selectedDate.split('-').map(Number);
                const isTue = new Date(yy, mm - 1, dd).getDay() === 2;
                const hol = holidays.find((h) => String(h.holiday_date).slice(0, 10) === selectedDate);
                if (!isTue && !hol) return null;
                return (
                  <div className="note" style={{ margin: 0, background: '#edf3ff', borderColor: '#cfe0fb', color: '#2463c7' }}>
                    <b>{hol ? hol.title : 'Tuesday Weekly Off'}</b>
                    {hol?.description ? ` · ${hol.description}` : ' · Weekly business off'}
                  </div>
                );
              })()}
            </div>
          )}

          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Agent</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr><td colSpan={3} className="empty">Loading...</td></tr>
                ) : dateRosterLeaves.length === 0 ? (
                  <tr><td colSpan={3} className="empty">No agent leaves in this view</td></tr>
                ) : (
                  rosterLeavesPg.paginatedItems.map((l) => (
                    <tr key={l.id}>
                      <td style={{ whiteSpace: 'nowrap' }}>{formatDate(l.leave_date)}</td>
                      <td>
                        <b>{l.agent_name || 'Agent'}</b>
                        {l.reason && <div className="muted" style={{ fontSize: 11 }}>{l.reason}</div>}
                      </td>
                      <td>
                        <span
                          className="pill"
                          style={
                            l.status === 'APPROVED'
                              ? { background: '#172033', color: '#ffffff', borderColor: '#172033' }
                              : undefined
                          }
                        >
                          {l.status}
                        </span>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={rosterLeavesPg.currentPage}
            totalItems={rosterLeavesPg.totalItems}
            pageSize={rosterLeavesPg.pageSize}
            onPageChange={rosterLeavesPg.setCurrentPage}
          />
        </div>
      </div>

      {/* Declared Company Holidays Table */}
      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Declared company holidays ({filteredHolidays.length})</h3>
            <div className="muted">Festival and national holidays declared across all routes</div>
          </div>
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
                <th>Date</th>
                <th>Description</th>
                {isAdmin && <th>Action</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={isAdmin ? 5 : 4} className="empty">Loading holidays...</td></tr>
              ) : filteredHolidays.length === 0 ? (
                <tr><td colSpan={isAdmin ? 5 : 4} className="empty">No holidays declared</td></tr>
              ) : (
                holidaysPg.paginatedItems.map((h) => (
                  <tr key={h.id}>
                    <td><b>{h.title}</b></td>
                    <td><span className="pill">{h.holiday_type || 'HOLIDAY'}</span></td>
                    <td style={{ whiteSpace: 'nowrap' }}>{formatDate(h.holiday_date || h.start_date)}</td>
                    <td>{h.description || '—'}</td>
                    {isAdmin && (
                      <td>
                        <div className="actions">
                          <button type="button" className="danger" onClick={() => setDeleteTarget(h)}>
                            Remove
                          </button>
                        </div>
                      </td>
                    )}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={holidaysPg.currentPage}
          totalItems={holidaysPg.totalItems}
          pageSize={holidaysPg.pageSize}
          onPageChange={holidaysPg.setCurrentPage}
          onPageSizeChange={holidaysPg.setPageSize}
        />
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
                      aria-label="Holiday type"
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
                  <button type="button" className="secondary" onClick={() => setShowAdd(false)}>
                    Cancel
                  </button>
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
