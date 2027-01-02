import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD, toYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import { getReceiptWhatsAppText, buildCollectionReceiptWhatsAppText } from '../utils/whatsappUtils';
import WhatsAppNotifyModal from '../components/WhatsAppNotifyModal';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function CollectionsPage() {
  const [collections, setCollections] = useState([]);
  const [groups, setGroups] = useState([]);
  const [groupMembers, setGroupMembers] = useState([]);
  const [allMembers, setAllMembers] = useState([]);
  const [agents, setAgents] = useState([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [groupFilter, setGroupFilter] = useState('ALL');
  const [modeFilter, setModeFilter] = useState('ALL');
  const [dateFilter, setDateFilter] = useState('');
  const [error, setError] = useState('');
  const [successReceipt, setSuccessReceipt] = useState(null);
  const [waRecipients, setWaRecipients] = useState([]);

  // Form modal state
  const [showForm, setShowForm] = useState(false);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    group_id: '',
    member_id: '',
    amount: '',
    payment_method: 'CASH',
    payment_reference: '',
    collection_date: getServerYMD(),
    agent_id: '',
    notes: '',
  });

  const loadCollectionsOnly = async ({ date = dateFilter, groupId = groupFilter, paymentMethod = modeFilter } = {}) => {
    try {
      const params = {};
      if (date) params.date = date;
      if (groupId && groupId !== 'ALL') params.groupId = groupId;
      if (paymentMethod && paymentMethod !== 'ALL') params.paymentMethod = paymentMethod;
      const cRes = await api.get('/admin/collections', { params });
      if (cRes.data?.success) setCollections(cRes.data.data || []);
    } catch (err) {
      console.error('Failed to filter collections:', err);
    }
  };

  const loadData = async () => {
    try {
      const params = {};
      if (dateFilter) params.date = dateFilter;
      if (groupFilter !== 'ALL') params.groupId = groupFilter;
      if (modeFilter !== 'ALL') params.paymentMethod = modeFilter;

      const [cRes, gRes, mRes, uRes] = await Promise.all([
        api.get('/admin/collections', { params }),
        api.get('/admin/groups'),
        api.get('/admin/members'),
        api.get('/admin/users'),
      ]);
      if (cRes.data?.success) setCollections(cRes.data.data || []);
      if (gRes.data?.success) setGroups(gRes.data.data || []);
      if (mRes.data?.success) setAllMembers(mRes.data.data || []);
      if (uRes.data?.success) {
        setAgents((uRes.data.data || []).filter((u) => u.role === 'COLLECTION_AGENT' && u.is_active));
      }
    } catch (err) {
      console.error('Failed to load collections:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['collections', 'groups', 'members', 'day_submissions'], () => {
    loadData();
  });

  const handleGroupChange = async (gid) => {
    const selectedGroup = groups.find((g) => String(g.id) === String(gid));
    setForm((prev) => ({
      ...prev,
      group_id: gid,
      member_id: '',
      amount: selectedGroup?.installment_amount ? String(selectedGroup.installment_amount) : prev.amount,
    }));
    if (!gid) {
      setGroupMembers([]);
      return;
    }
    try {
      const res = await api.get(`/admin/groups/${gid}`);
      if (res.data?.success) {
        setGroupMembers(res.data.data?.members || []);
      }
    } catch {
      setGroupMembers([]);
    }
  };

  const openRecordForm = () => {
    setError('');
    setForm({
      group_id: '',
      member_id: '',
      amount: '',
      payment_method: 'CASH',
      payment_reference: '',
      collection_date: getServerYMD(),
      agent_id: '',
      notes: '',
    });
    setGroupMembers([]);
    setShowForm(true);
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setSaving(true);
    try {
      const payload = {
        group_id: Number(form.group_id),
        member_id: Number(form.member_id),
        amount: Number(form.amount),
        payment_method: form.payment_method,
        payment_reference: form.payment_reference.trim() || null,
        collection_date: form.collection_date || getServerYMD(),
        notes: form.notes.trim() || null,
        allow_advance: true,
        allow_off_cycle: true,
        ...(form.agent_id ? { agent_id: Number(form.agent_id) } : {}),
      };
      const res = await api.post('/admin/collections', payload);
      const savedMember =
        groupMembers.find((m) => Number(m.member_id || m.id) === Number(form.member_id)) ||
        allMembers.find((m) => Number(m.id) === Number(form.member_id));
      const savedGroup = groups.find((g) => Number(g.id) === Number(form.group_id));
      const savedAgent = agents.find((a) => Number(a.id) === Number(form.agent_id));

      setSuccessReceipt({
        receiptNumber: res.data?.receiptNumber || res.data?.receipt_number || 'REC',
        memberName: savedMember?.full_name || 'Subscriber',
        memberPhone: savedMember?.phone || '',
        groupName: savedGroup?.group_name || 'Chit Scheme',
        groupCode: savedGroup?.group_code || '',
        amount: payload.amount,
        paymentMethod: payload.payment_method,
        agentName: savedAgent?.full_name || 'Administrator',
        date: payload.collection_date,
      });
      if (savedMember?.phone && String(savedMember.phone).replace(/\D/g, '').length >= 10) {
        setWaRecipients([
          {
            key: String(savedMember.member_id || savedMember.id),
            name: savedMember.full_name || 'Member',
            phone: savedMember.phone,
            message: buildCollectionReceiptWhatsAppText({
              memberName: savedMember.full_name || 'Member',
              groupName: savedGroup?.group_name || 'Your chit',
              amount: payload.amount,
              date: payload.collection_date,
              agentName: savedAgent?.full_name || 'Admin',
              paymentMethod: payload.payment_method,
            }),
          },
        ]);
      }
      setShowForm(false);
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to record collection.'));
    } finally {
      setSaving(false);
    }
  };

  const todayYmd = getServerYMD();

  const filteredCollections = useMemo(() => {
    const q = search.trim().toLowerCase();
    return collections.filter((c) => {
      if (dateFilter && toYMD(c.collection_date || c.created_at) !== dateFilter) {
        return false;
      }
      if (groupFilter !== 'ALL' && String(c.group_id) !== String(groupFilter) && String(c.group_name) !== groupFilter) {
        return false;
      }
      if (modeFilter !== 'ALL' && String(c.payment_method || '').trim().toUpperCase() !== modeFilter) {
        return false;
      }
      if (!q) return true;
      return (
        String(c.member_name || '').toLowerCase().includes(q) ||
        String(c.group_name || '').toLowerCase().includes(q) ||
        String(c.agent_name || '').toLowerCase().includes(q) ||
        String(c.notes || '').toLowerCase().includes(q) ||
        String(c.receipt_number || '').toLowerCase().includes(q)
      );
    });
  }, [collections, search, groupFilter, modeFilter, dateFilter]);

  const cardScopeLabel =
    dateFilter === todayYmd
      ? 'Today'
      : dateFilter || search.trim() || groupFilter !== 'ALL' || modeFilter !== 'ALL'
      ? 'Filtered'
      : 'Total';

  const colsPg = usePagination(filteredCollections, 15, `${dateFilter}|${groupFilter}|${modeFilter}|${search}`);
  const totalFiltered = filteredCollections.reduce((s, c) => s + Number(c.amount || 0), 0);
  const selectableMembers = groupMembers.length > 0 ? groupMembers : allMembers;

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

      {successReceipt && (
        <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b', display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10 }}>
          <div>
            <b>Collection saved!</b> {successReceipt.memberName} · {successReceipt.groupName} · <b>{money(successReceipt.amount)}</b> ({successReceipt.paymentMethod})
          </div>
          <div className="actions">
            {successReceipt.memberPhone && (
              <button
                type="button"
                className="secondary"
                onClick={() =>
                  setWaRecipients([
                    {
                      key: successReceipt.receiptNumber || successReceipt.memberPhone,
                      name: successReceipt.memberName || 'Member',
                      phone: successReceipt.memberPhone,
                      message: getReceiptWhatsAppText(successReceipt),
                    },
                  ])
                }
              >
                Share WhatsApp receipt
              </button>
            )}
            <button type="button" className="secondary" onClick={() => setSuccessReceipt(null)}>
              Dismiss
            </button>
          </div>
        </div>
      )}

      <div className="cards">
        <div className="card">
          <span className={`card-scope ${dateFilter === todayYmd ? 'today' : ''}`}>{cardScopeLabel}</span>
          <small>Collection Entries</small>
          <div className="metric">{filteredCollections.length}</div>
        </div>
        <div className="card">
          <span className={`card-scope ${dateFilter === todayYmd ? 'today' : ''}`}>{cardScopeLabel}</span>
          <small>Amount Collected</small>
          <div className="metric positive">{money(totalFiltered)}</div>
        </div>
        <div className="card">
          <span className={`card-scope ${dateFilter === todayYmd ? 'today' : ''}`}>{cardScopeLabel}</span>
          <small>Cash Total</small>
          <div className="metric">
            {money(filteredCollections.filter((c) => String(c.payment_method || '').trim().toUpperCase() === 'CASH').reduce((s, c) => s + Number(c.amount || 0), 0))}
          </div>
        </div>
        <div className="card">
          <span className={`card-scope ${dateFilter === todayYmd ? 'today' : ''}`}>{cardScopeLabel}</span>
          <small>UPI Total</small>
          <div className="metric">
            {money(filteredCollections.filter((c) => String(c.payment_method || '').trim().toUpperCase() === 'UPI').reduce((s, c) => s + Number(c.amount || 0), 0))}
          </div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Collection entries</h3>
            <div className="muted">Flexible any-amount and multi-date receipts</div>
          </div>
          <button type="button" onClick={openRecordForm}>
            + Record collection
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            aria-label="Search member, chit, agent, or note"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search member, chit, agent, or note..."
          />
          <input
            type="date"
            aria-label="Filter collections by date"
            value={dateFilter}
            onChange={(e) => {
              const nextDate = e.target.value;
              setDateFilter(nextDate);
              loadCollectionsOnly({ date: nextDate, groupId: groupFilter, paymentMethod: modeFilter });
            }}
            style={{ maxWidth: 165 }}
          />
          <button
            type="button"
            className={dateFilter === todayYmd ? '' : 'secondary'}
            onClick={() => {
              const nextDate = dateFilter === todayYmd ? '' : todayYmd;
              setDateFilter(nextDate);
              loadCollectionsOnly({ date: nextDate, groupId: groupFilter, paymentMethod: modeFilter });
            }}
          >
            {dateFilter === todayYmd ? 'All Days' : 'Today'}
          </button>
          <select
            aria-label="Filter collections by chit group"
            value={groupFilter}
            onChange={(e) => {
              const nextGroup = e.target.value;
              setGroupFilter(nextGroup);
              loadCollectionsOnly({ date: dateFilter, groupId: nextGroup, paymentMethod: modeFilter });
            }}
          >
            <option value="ALL">All Chit Groups</option>
            {groups.map((g) => (
              <option key={g.id} value={g.id}>{g.group_name}</option>
            ))}
          </select>
          <select
            aria-label="Filter collections by payment mode"
            value={modeFilter}
            onChange={(e) => {
              const nextMode = e.target.value;
              setModeFilter(nextMode);
              loadCollectionsOnly({ date: dateFilter, groupId: groupFilter, paymentMethod: nextMode });
            }}
          >
            <option value="ALL">All Payment Modes</option>
            <option value="CASH">Cash</option>
            <option value="UPI">UPI</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Member</th>
                <th>Chit</th>
                <th>Collected by</th>
                <th>Mode</th>
                <th>Amount</th>
                <th>Note</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={8} className="empty">Loading collections...</td></tr>
              ) : filteredCollections.length === 0 ? (
                <tr><td colSpan={8} className="empty">No records yet</td></tr>
              ) : (
                colsPg.paginatedItems.map((x) => (
                  <tr key={x.id}>
                    <td>{formatDate(x.collection_date || x.created_at)}</td>
                    <td>
                      <b>{x.member_name || 'Member'}</b>
                      {x.member_phone && <div className="muted" style={{ fontSize: 11 }}>{x.member_phone}</div>}
                    </td>
                    <td>{x.group_name || '—'}</td>
                    <td>{x.agent_name || 'Administrator'}</td>
                    <td><span className="pill">{x.payment_method || 'CASH'}</span></td>
                    <td className="positive"><b>{money(x.amount)}</b></td>
                    <td>{x.notes || x.payment_reference || '—'}</td>
                    <td>
                      {x.member_phone ? (
                        <button
                          type="button"
                          className="secondary"
                          onClick={() =>
                            setWaRecipients([
                              {
                                key: String(x.id),
                                name: x.member_name || 'Member',
                                phone: x.member_phone,
                                message: getReceiptWhatsAppText(x),
                              },
                            ])
                          }
                        >
                          WhatsApp
                        </button>
                      ) : (
                        '—'
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={colsPg.currentPage}
          totalItems={colsPg.totalItems}
          pageSize={colsPg.pageSize}
          onPageChange={colsPg.setCurrentPage}
          onPageSizeChange={colsPg.setPageSize}
        />
      </div>

      {/* Record Collection Modal matching chit_manager_redesigned.html #modal .modal > .dialog */}
      {showForm && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowForm(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowForm(false)}>✕</button>
              <h2>Record Collection</h2>
            {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

            <form onSubmit={handleSubmit}>
              <div className="formgrid">
                <div className="field">
                  <label>Chit group *</label>
                  <select
                    aria-label="Chit group"
                    required
                    value={form.group_id}
                    onChange={(e) => handleGroupChange(e.target.value)}
                  >
                    <option value="">Select chit group</option>
                    {groups.filter((g) => g.status === 'ACTIVE').map((g) => (
                      <option key={g.id} value={g.id}>
                        {g.group_name} ({money(g.installment_amount)})
                      </option>
                    ))}
                  </select>
                </div>

                <div className="field">
                  <label>Member *</label>
                  <select
                    aria-label="Member"
                    required
                    value={form.member_id}
                    onChange={(e) => setForm({ ...form, member_id: e.target.value })}
                  >
                    <option value="">Select member</option>
                    {selectableMembers.map((m) => {
                      const mid = m.member_id || m.id;
                      return (
                        <option key={mid} value={mid}>
                          {m.full_name} · {m.phone}
                        </option>
                      );
                    })}
                  </select>
                </div>

                <div className="field">
                  <label>Amount (₹) *</label>
                  <input
                    type="number"
                    required
                    min="1"
                    step="0.01"
                    value={form.amount}
                    onChange={(e) => setForm({ ...form, amount: e.target.value })}
                    placeholder="Enter any collected amount"
                  />
                </div>

                <div className="field">
                  <label>Payment mode *</label>
                  <select
                    aria-label="Payment mode"
                    value={form.payment_method}
                    onChange={(e) => setForm({ ...form, payment_method: e.target.value })}
                  >
                    <option value="CASH">Cash</option>
                    <option value="UPI">UPI</option>
                    <option value="BANK_TRANSFER">Bank Transfer</option>
                    <option value="CHEQUE">Cheque</option>
                  </select>
                </div>

                <div className="field">
                  <label>Collection date *</label>
                  <input
                    type="date"
                    required
                    value={form.collection_date}
                    onChange={(e) => setForm({ ...form, collection_date: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Collected by agent (optional)</label>
                  <select
                    aria-label="Collected by agent"
                    value={form.agent_id}
                    onChange={(e) => setForm({ ...form, agent_id: e.target.value })}
                  >
                    <option value="">Administrator (Direct)</option>
                    {agents.map((a) => (
                      <option key={a.id} value={a.id}>{a.full_name}</option>
                    ))}
                  </select>
                </div>

                <div className="field">
                  <label>Payment reference</label>
                  <input
                    value={form.payment_reference}
                    onChange={(e) => setForm({ ...form, payment_reference: e.target.value })}
                    placeholder="UPI ID / receipt note"
                  />
                </div>

                <div className="field full">
                  <label>Note</label>
                  <textarea
                    value={form.notes}
                    onChange={(e) => setForm({ ...form, notes: e.target.value })}
                    placeholder="Optional note or multi-date details"
                  />
                </div>
              </div>

              <div className="actions">
                <button type="submit" disabled={saving}>
                  {saving ? 'Saving...' : 'Save collection'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowForm(false)}>
                  Cancel
                </button>
              </div>
            </form>
            </div>
          </div>
        </div>
      )}

      <WhatsAppNotifyModal
        isOpen={waRecipients.length > 0}
        onClose={() => setWaRecipients([])}
        recipients={waRecipients}
      />
    </>
  );
}
