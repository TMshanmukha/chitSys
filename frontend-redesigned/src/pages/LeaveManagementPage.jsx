import React, { useEffect, useMemo, useState } from 'react';
import {
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  RotateCcw,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import ConfirmModal from '../components/ConfirmModal';
import Pagination, { usePagination } from '../components/Pagination';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import { formatDate, getServerDate, getServerYMD, ymd, onServerTimeSync } from '../utils/dateUtils';

const label = (date) => formatDate(date);

export default function LeaveManagementPage() {
  const { user, isAdmin } = useAuth();

  const [leaves, setLeaves] = useState([]);
  const [holidaysList, setHolidaysList] = useState([]);
  const [usersList, setUsersList] = useState([]);

  const [month, setMonth] = useState(getServerDate());
  const [todayYmd, setTodayYmd] = useState(getServerYMD());

  // Agent leave submission state (shown only to Agents, never Admin)
  const [start, setStart] = useState(getServerYMD());
  const [end, setEnd] = useState(getServerYMD());
  const [reason, setReason] = useState('');

  // Admin review confirm modal state
  const [reviewConfirm, setReviewConfirm] = useState(null);

  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  const [filterAgent, setFilterAgent] = useState('ALL');
  const [filterStatus, setFilterStatus] = useState('ALL');
  const [leaveSearch, setLeaveSearch] = useState('');

  useEffect(() => {
    return onServerTimeSync(() => {
      setTodayYmd(getServerYMD());
    });
  }, []);

  const refresh = async () => {
    try {
      const [res, holRes] = await Promise.all([
        api.get(isAdmin ? '/admin/leaves' : '/agent/leaves'),
        api.get(isAdmin ? '/admin/holidays' : '/agent/holidays').catch(() => ({ data: { data: { holidays: [] } } })),
      ]);
      setLeaves(res.data?.leaves || []);
      setHolidaysList(holRes.data?.data?.holidays || []);
      setError('');
    } catch (e) {
      setError(getFriendlyErrorMessage(e, 'Could not load leave records.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    refresh();
    if (isAdmin) {
      api.get('/admin/agents?role=ALL')
        .then((u) => setUsersList(u.data?.data || []))
        .catch(() => {});
    }
  }, [isAdmin]);

  useRealtimeSync(['leaves', 'agents'], () => {
    refresh();
  });

  const days = useMemo(() => {
    const first = new Date(month.getFullYear(), month.getMonth(), 1);
    const last = new Date(month.getFullYear(), month.getMonth() + 1, 0);
    return [
      ...Array(first.getDay()).fill(null),
      ...Array.from({ length: last.getDate() }, (_, i) => ymd(new Date(month.getFullYear(), month.getMonth(), i + 1))),
    ];
  }, [month]);

  const selectedAgent = useMemo(() => {
    if (isAdmin) {
      if (filterAgent !== 'ALL') {
        return usersList.find((u) => String(u.id) === String(filterAgent)) || null;
      }
      return null;
    }
    return user;
  }, [isAdmin, filterAgent, usersList, user]);

  const joiningDate = useMemo(() => {
    if (selectedAgent?.created_at) return String(selectedAgent.created_at).slice(0, 10);
    if (isAdmin && filterAgent === 'ALL') return null;
    if (user?.created_at) return String(user.created_at).slice(0, 10);
    return todayYmd;
  }, [selectedAgent, isAdmin, filterAgent, user, todayYmd]);

  const filteredLeaves = useMemo(() => {
    const q = leaveSearch.trim().toLowerCase();
    return leaves.filter((l) => {
      if (filterAgent !== 'ALL' && String(l.agent_id) !== String(filterAgent)) return false;
      if (filterStatus !== 'ALL' && String(l.status).toUpperCase() !== filterStatus) return false;
      if (!q) return true;
      return (
        String(l.agent_name || '').toLowerCase().includes(q) ||
        String(l.reason || '').toLowerCase().includes(q) ||
        String(label(l.leave_date) || '').toLowerCase().includes(q)
      );
    });
  }, [leaves, filterAgent, filterStatus, leaveSearch]);

  const statusFor = (date) => filteredLeaves.filter((l) => String(l.leave_date).slice(0, 10) === date);

  const monthPrefix = useMemo(() => {
    const yr = month.getFullYear();
    const mo = String(month.getMonth() + 1).padStart(2, '0');
    return `${yr}-${mo}`;
  }, [month]);

  const monthFilteredLeaves = useMemo(
    () => filteredLeaves.filter((l) => String(l.leave_date).slice(0, 7) === monthPrefix),
    [filteredLeaves, monthPrefix]
  );

  const pendingApprovalsCount = useMemo(
    () => monthFilteredLeaves.filter((l) => l.status === 'PENDING').length,
    [monthFilteredLeaves]
  );
  const approvedLeavesCount = useMemo(
    () => monthFilteredLeaves.filter((l) => l.status === 'APPROVED').length,
    [monthFilteredLeaves]
  );

  const workingDaysInMonth = useMemo(() => {
    if (isAdmin && filterAgent === 'ALL') return null;
    const effectiveJoining = joiningDate || todayYmd;
    return days.filter((d) => {
      if (!d) return false;
      if (d < effectiveJoining || d > todayYmd) return false;
      const isApprovedLeave = filteredLeaves.some(
        (l) => String(l.leave_date).slice(0, 10) === d && l.status === 'APPROVED'
      );
      return !isApprovedLeave;
    }).length;
  }, [days, joiningDate, todayYmd, filteredLeaves, isAdmin, filterAgent]);

  const leavesPg = usePagination(filteredLeaves, 10, `${filterAgent}|${filterStatus}|${leaveSearch}`);

  // Agent-only leave request submission
  const submitLeaveRequest = async (e) => {
    e.preventDefault();
    if (isAdmin) return;
    setError('');
    setSuccess('');
    if (end < start) {
      setError('Through date must be on or after From date.');
      return;
    }
    setBusy(true);
    try {
      const r = await api.post('/agent/leaves', {
        start_date: start,
        end_date: end,
        reason: reason.trim(),
      });
      setSuccess(r.data?.message || 'Leave request submitted for approval.');
      setReason('');
      await refresh();
    } catch (e) {
      setError(getFriendlyErrorMessage(e, 'Could not submit leave request.'));
    } finally {
      setBusy(false);
    }
  };

  const handleConfirmReview = async () => {
    if (!reviewConfirm?.leave) return;
    const { leave, decision } = reviewConfirm;
    setBusy(true);
    setError('');
    setSuccess('');
    try {
      await api.put(`/admin/leaves/${leave.id}/review`, { decision, assignments: [] });
      setSuccess(
        decision === 'APPROVED'
          ? `Leave approved for ${leave.agent_name || 'agent'}.`
          : `Leave request rejected for ${leave.agent_name || 'agent'}.`
      );
      setReviewConfirm(null);
      await refresh();
    } catch (e) {
      setError(getFriendlyErrorMessage(e, 'Could not update leave request.'));
      setReviewConfirm(null);
    } finally {
      setBusy(false);
    }
  };

  const resetFilters = () => {
    setFilterAgent('ALL');
    setFilterStatus('ALL');
    setMonth(getServerDate());
  };

  const collectionAgents = useMemo(
    () => usersList.filter((u) => u.role === 'COLLECTION_AGENT'),
    [usersList]
  );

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

      {/* Top Filter Panel matching chit_manager_redesigned.html */}
      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>{isAdmin ? 'Agent leave requests' : 'My leave calendar'}</h3>
            <div className="muted">
              {isAdmin ? 'Manage agent leaves and attendance.' : 'View holidays, attendance, and submit leave requests.'}
            </div>
          </div>
          <button type="button" className="secondary" onClick={resetFilters} style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
            <RotateCcw className="w-3.5 h-3.5" />
            <span>Reset Filters</span>
          </button>
        </div>

        <div className="formgrid" style={{ gridTemplateColumns: 'repeat(2, minmax(0, 1fr))', gap: 14 }}>
          <div className="field">
            <label>Field Agent</label>
            {isAdmin ? (
              <select aria-label="Filter leave calendar by agent" value={filterAgent} onChange={(e) => setFilterAgent(e.target.value)}>
                <option value="ALL">All Field Agents</option>
                {collectionAgents.map((u) => (
                  <option key={u.id} value={u.id}>
                    {u.full_name}
                  </option>
                ))}
              </select>
            ) : (
              <input readOnly value={user?.full_name || 'My Leaves'} />
            )}
          </div>

          <div className="field">
            <label>Month / Year</label>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              <button
                type="button"
                className="secondary"
                aria-label="Previous month"
                onClick={() => setMonth(new Date(month.getFullYear(), month.getMonth() - 1, 1))}
                title="Previous Month"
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
                onClick={() => setMonth(new Date(month.getFullYear(), month.getMonth() + 1, 1))}
                title="Next Month"
                style={{ padding: '9px 11px' }}
              >
                <ChevronRight className="w-4 h-4" />
              </button>
              <button
                type="button"
                onClick={() => setMonth(getServerDate())}
                title="Current Month"
                style={{ padding: '9px 14px' }}
              >
                Today
              </button>
            </div>
          </div>
        </div>
      </div>

      {/* Main Grid: Calendar + Right Summary/Apply Column */}
      <div className="grid grid-cols-1 lg:grid-cols-[1.28fr_.72fr] gap-4 items-start">
        {/* Calendar Panel */}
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
                <span>{month.toLocaleDateString(undefined, { month: 'long', year: 'numeric' })}</span>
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
                  Holiday / Pending
                </span>
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                  <span style={{ width: 7, height: 7, borderRadius: '50%', background: '#172033' }} />
                  Leave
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

          {/* Weekday Headers */}
          <div className="grid grid-cols-7 text-center text-[10px] font-bold uppercase text-[#748096] mb-2">
            {['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'].map((d) => (
              <div key={d} className="py-1">
                {d}
              </div>
            ))}
          </div>

          {/* Calendar Days */}
          <div className="grid grid-cols-7 gap-1.5">
            {days.map((date, i) => {
              if (!date) {
                return <div key={`blank-${i}`} className="h-16 sm:h-[74px]" />;
              }

              const items = statusFor(date);
              const approved = items.some((x) => x.status === 'APPROVED');
              const pending = items.some((x) => x.status === 'PENDING');
              const isFuture = date > todayYmd;
              const isToday = date === todayYmd;
              const isJoiningDate = Boolean(joiningDate) && date === joiningDate;
              const isBeforeJoining = Boolean(joiningDate) && date < joiningDate;

              const [y, mStr, dStr] = date.split('-').map(Number);
              const isTuesday = new Date(y, mStr - 1, dStr).getDay() === 2;
              const declaredHoliday = holidaysList.find((h) => String(h.holiday_date).slice(0, 10) === date);

              let borderStyle = isToday ? '1.5px solid #2463c7' : '1px solid #e7ebf2';
              let bgStyle = '#ffffff';
              let dotColor = null;
              let badge = null;

              if (approved) {
                bgStyle = '#f8f9fb';
                borderStyle = isToday ? '1.5px solid #2463c7' : '1px solid #cbd5e1';
                dotColor = '#172033';
                badge = (
                  <span
                    style={{
                      display: 'block',
                      width: '100%',
                      textAlign: 'center',
                      padding: '2px 4px',
                      borderRadius: 6,
                      background: '#172033',
                      color: '#ffffff',
                      fontSize: 10,
                      fontWeight: 700,
                    }}
                  >
                    Leave
                  </span>
                );
              } else if (pending) {
                bgStyle = '#f5f8ff';
                borderStyle = '1px solid #bfd4f8';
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
                    Pending
                  </span>
                );
              } else if (isTuesday) {
                bgStyle = '#f8fbff';
                borderStyle = isToday ? '1.5px solid #2463c7' : '1px solid #dce7fb';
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
                    title="Tuesday Weekly Off"
                  >
                    Tue Off
                  </span>
                );
              } else if (declaredHoliday) {
                bgStyle = '#f8fbff';
                borderStyle = isToday ? '1.5px solid #2463c7' : '1px solid #dce7fb';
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
                    title={declaredHoliday.title || 'Holiday'}
                  >
                    {declaredHoliday.title || 'Holiday'}
                  </span>
                );
              } else if (isJoiningDate) {
                bgStyle = '#f8fbff';
                borderStyle = '1px solid #bfd4f8';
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
                    Joined ★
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
              } else if (!isFuture) {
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
                  style={{
                    height: 74,
                    borderRadius: 12,
                    border: borderStyle,
                    background: bgStyle,
                    padding: '7px 8px',
                    display: 'flex',
                    flexDirection: 'column',
                    justifyContent: 'space-between',
                  }}
                  title={
                    isTuesday
                      ? `${date}: Tuesday Weekly Off`
                      : declaredHoliday
                      ? `${date}: ${declaredHoliday.title || 'Holiday'}`
                      : items.length > 0
                      ? items.map((x) => `${x.agent_name || 'Agent'}: ${x.status} (${x.reason || 'No reason'})`).join('\n')
                      : date
                  }
                >
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                    <span style={{ fontSize: 12, fontWeight: 700, color: isBeforeJoining ? '#9aa5b5' : '#172033' }}>
                      {Number(date.slice(-2))}
                    </span>
                    {dotColor && (
                      <span style={{ width: 6, height: 6, borderRadius: '50%', background: dotColor }} />
                    )}
                  </div>
                  <div>{badge}</div>
                </div>
              );
            })}
          </div>
        </div>

        {/* Right Column: Admin sees Summary ONLY; Agent sees Summary + Apply Leave Form */}
        <div className="space-y-4">
          <div className="panel" style={{ margin: 0 }}>
            <div className="panelhead" style={{ marginBottom: 12 }}>
              <div>
                <h3>Leave Summary</h3>
                <div className="muted">
                  {isAdmin
                    ? 'Approve or reject agent leave requests.'
                    : 'Your monthly attendance and leave count.'}
                </div>
              </div>
            </div>

            <div className="grid grid-cols-3 gap-2.5">
              <div
                style={{
                  padding: 12,
                  borderRadius: 12,
                  border: '1px solid #e7ebf2',
                  background: '#fafbfc',
                }}
              >
                <div style={{ fontSize: 10, fontWeight: 700, color: '#2463c7', letterSpacing: '.4px' }}>PENDING</div>
                <div style={{ fontSize: 20, fontWeight: 800, color: '#172033', marginTop: 4 }}>
                  {pendingApprovalsCount}
                </div>
              </div>

              <div
                style={{
                  padding: 12,
                  borderRadius: 12,
                  border: '1px solid #e7ebf2',
                  background: '#fafbfc',
                }}
              >
                <div style={{ fontSize: 10, fontWeight: 700, color: '#748096', letterSpacing: '.4px' }}>APPROVED</div>
                <div style={{ fontSize: 20, fontWeight: 800, color: '#172033', marginTop: 4 }}>
                  {approvedLeavesCount}
                </div>
              </div>

              <div
                style={{
                  padding: 12,
                  borderRadius: 12,
                  border: '1px solid #e7ebf2',
                  background: '#fafbfc',
                }}
              >
                <div style={{ fontSize: 10, fontWeight: 700, color: '#748096', letterSpacing: '.4px' }}>WORKED</div>
                <div style={{ fontSize: 14, fontWeight: 800, color: '#2463c7', marginTop: 6 }}>
                  {workingDaysInMonth !== null ? `${workingDaysInMonth} Day${workingDaysInMonth !== 1 ? 's' : ''}` : 'Select...'}
                </div>
              </div>
            </div>

            <div
              style={{
                marginTop: 12,
                padding: 12,
                borderRadius: 12,
                border: '1px solid #e7ebf2',
                background: '#fafbfc',
                fontSize: 12,
                color: '#748096',
                lineHeight: 1.7,
              }}
            >
              <div>
                Selected Agent Enrolment:{' '}
                <strong style={{ color: '#2463c7' }}>
                  {joiningDate ? label(joiningDate) : 'Select an Agent to view'}
                </strong>
              </div>
              {isAdmin && (
                <div>
                  Filtering Agent:{' '}
                  <strong style={{ color: '#172033' }}>
                    {filterAgent === 'ALL'
                      ? 'All Agents'
                      : collectionAgents.find((u) => String(u.id) === String(filterAgent))?.full_name || filterAgent}
                  </strong>
                </div>
              )}
            </div>
          </div>

          {/* Apply for leave form — strictly shown ONLY for Collection Agents, never Admin */}
          {!isAdmin && (
            <div className="panel" style={{ margin: 0 }}>
              <div className="panelhead">
                <div>
                  <h3>Apply for leave</h3>
                  <div className="muted">Submit dates for administrator approval</div>
                </div>
              </div>

              <form onSubmit={submitLeaveRequest} className="space-y-3">
                <div className="field">
                  <label>From date *</label>
                  <input
                    required
                    type="date"
                    value={start}
                    onChange={(e) => {
                      setStart(e.target.value);
                      if (end < e.target.value) setEnd(e.target.value);
                    }}
                  />
                </div>

                <div className="field">
                  <label>Through date *</label>
                  <input
                    required
                    type="date"
                    min={start}
                    value={end}
                    onChange={(e) => setEnd(e.target.value)}
                  />
                </div>

                <div className="field">
                  <label>Reason *</label>
                  <input
                    required
                    value={reason}
                    onChange={(e) => setReason(e.target.value)}
                    placeholder="Medical, personal, or family note"
                  />
                </div>

                <button type="submit" disabled={busy} style={{ width: '100%' }}>
                  {busy ? 'Submitting...' : 'Submit leave request'}
                </button>
              </form>
            </div>
          )}
        </div>
      </div>

      {/* Leave Requests Table matching chit_manager_redesigned.html */}
      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>{isAdmin ? 'Agent leave requests' : 'My leave requests'} ({filteredLeaves.length})</h3>
            <div className="muted">
              {isAdmin ? 'Approve or reject incoming agent leave applications' : 'Track your submitted leave requests and status'}
            </div>
          </div>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={leaveSearch}
            onChange={(e) => setLeaveSearch(e.target.value)}
            placeholder="Search agent, date, or reason..."
          />
          <select aria-label="Filter leave requests by status" value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)}>
            <option value="ALL">All Statuses ({leaves.length})</option>
            <option value="PENDING">Pending</option>
            <option value="APPROVED">Approved</option>
            <option value="REJECTED">Rejected</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                {isAdmin && <th>Agent</th>}
                <th>Leave Date</th>
                <th>Reason</th>
                <th>Status</th>
                {isAdmin && <th>Action</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={isAdmin ? 5 : 3} className="empty">Loading leave requests...</td>
                </tr>
              ) : filteredLeaves.length === 0 ? (
                <tr>
                  <td colSpan={isAdmin ? 5 : 3} className="empty">No leave requests found</td>
                </tr>
              ) : (
                leavesPg.paginatedItems.map((l) => (
                  <tr key={l.id}>
                    {isAdmin && (
                      <td>
                        <b>{l.agent_name || 'Agent'}</b>
                      </td>
                    )}
                    <td style={{ whiteSpace: 'nowrap' }}>{label(l.leave_date)}</td>
                    <td>{l.reason || '—'}</td>
                    <td>
                      <span
                        className="pill"
                        style={
                          l.status === 'APPROVED'
                            ? { background: '#172033', color: '#ffffff', borderColor: '#172033' }
                            : l.status === 'REJECTED'
                            ? { background: '#fff0f0', color: '#c34848', borderColor: '#f7d6d8' }
                            : undefined
                        }
                      >
                        {l.status}
                      </span>
                    </td>
                    {isAdmin && (
                      <td>
                        {l.status === 'PENDING' ? (
                          <div className="actions">
                            <button
                              type="button"
                              onClick={() => setReviewConfirm({ leave: l, decision: 'APPROVED' })}
                            >
                              Approve
                            </button>
                            <button
                              type="button"
                              className="danger"
                              onClick={() => setReviewConfirm({ leave: l, decision: 'REJECTED' })}
                            >
                              Reject
                            </button>
                          </div>
                        ) : (
                          '—'
                        )}
                      </td>
                    )}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={leavesPg.currentPage}
          totalItems={leavesPg.totalItems}
          pageSize={leavesPg.pageSize}
          onPageChange={leavesPg.setCurrentPage}
          onPageSizeChange={leavesPg.setPageSize}
        />
      </div>

      <ConfirmModal
        isOpen={Boolean(reviewConfirm)}
        onClose={() => !busy && setReviewConfirm(null)}
        onConfirm={handleConfirmReview}
        isLoading={busy}
        variant={reviewConfirm?.decision === 'REJECTED' ? 'danger' : 'primary'}
        title={reviewConfirm?.decision === 'REJECTED' ? 'Reject Leave Request' : 'Approve Leave Request'}
        message={
          reviewConfirm?.decision === 'REJECTED'
            ? `Reject leave request from ${reviewConfirm?.leave?.agent_name || 'agent'} for ${label(reviewConfirm?.leave?.leave_date)}?`
            : `Approve leave request from ${reviewConfirm?.leave?.agent_name || 'agent'} for ${label(reviewConfirm?.leave?.leave_date)}?`
        }
        confirmLabel={reviewConfirm?.decision === 'REJECTED' ? 'Reject Leave' : 'Approve Leave'}
        cancelLabel="Cancel"
      />
    </>
  );
}
