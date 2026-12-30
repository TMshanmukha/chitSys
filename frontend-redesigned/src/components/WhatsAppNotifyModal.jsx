import React, { useState, useEffect } from 'react';
import { createPortal } from 'react-dom';
import { buildWhatsAppUrl } from '../utils/whatsappUtils';

/**
 * Clean step-by-step WhatsApp confirmation dialog matching `chit_manager_redesigned.html`.
 * Handles single and multi-member sends cleanly without browser popup blocking.
 */
export default function WhatsAppNotifyModal({ isOpen, onClose, recipients = [] }) {
  const [stage, setStage] = useState('CONFIRM'); // 'CONFIRM' | 'REMAINING'
  const [sentIds, setSentIds] = useState(new Set());

  const validRecipients = (recipients || []).filter((r) => Boolean(buildWhatsAppUrl(r.phone, r.message)));

  useEffect(() => {
    if (isOpen) {
      setStage('CONFIRM');
      setSentIds(new Set());
    }
  }, [isOpen, recipients]);

  if (!isOpen || validRecipients.length === 0) return null;

  const first = validRecipients[0];
  const remaining = validRecipients.slice(1);

  const handleContinue = () => {
    const firstUrl = buildWhatsAppUrl(first.phone, first.message);
    if (firstUrl) {
      window.open(firstUrl, '_blank');
    }
    if (remaining.length === 0) {
      onClose?.();
      return;
    }
    setSentIds(new Set([first.key || first.phone]));
    setStage('REMAINING');
  };

  const handleSendIndividual = (rec) => {
    const url = buildWhatsAppUrl(rec.phone, rec.message);
    if (url) {
      window.open(url, '_blank');
      setSentIds((prev) => new Set([...prev, rec.key || rec.phone]));
    }
  };

  return createPortal(
    <div className="app-dialog-backdrop" onClick={onClose}>
      <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="app-dialog-mark">{stage === 'CONFIRM' ? '?' : '✓'}</div>

        {stage === 'CONFIRM' ? (
          <>
            <h3>WhatsApp notification</h3>
            <div className="app-dialog-message">
              Would you like to send a WhatsApp message to{' '}
              {validRecipients.length === 1
                ? validRecipients[0].name || 'this member'
                : `${validRecipients.length} members`}
              ?
            </div>

            <div className="app-dialog-steps">
              <div className="app-dialog-step">
                <b>1</b>
                <span>Review the prepared message below.</span>
              </div>
              <div className="app-dialog-step">
                <b>2</b>
                <span>WhatsApp opens with the message filled in cleanly.</span>
              </div>
              <div className="app-dialog-step">
                <b>3</b>
                <span>Tap Send inside WhatsApp to deliver it. Select Cancel to skip.</span>
              </div>
            </div>

            <div
              style={{
                background: '#f8fafc',
                border: '1px solid #e4eaf2',
                borderRadius: 11,
                padding: '10px 12px',
                fontSize: 12,
                color: '#334155',
                whiteSpace: 'pre-line',
                maxHeight: 135,
                overflowY: 'auto',
                lineHeight: 1.5,
              }}
            >
              {first.message}
            </div>

            <div className="app-dialog-actions">
              <button type="button" className="cancel" onClick={onClose}>
                ✕ Cancel
              </button>
              <button type="button" onClick={handleContinue}>
                Continue
              </button>
            </div>
          </>
        ) : (
          <>
            <h3>WhatsApp chats ready</h3>
            <div className="app-dialog-message">
              The first WhatsApp chat opened for <b>{first.name}</b>. Open each remaining member below to send their message without pop-up blocking.
            </div>

            <div
              style={{
                marginTop: 12,
                display: 'grid',
                gap: 8,
                maxHeight: 220,
                overflowY: 'auto',
              }}
            >
              {remaining.map((rec, idx) => {
                const k = rec.key || rec.phone || idx;
                const opened = sentIds.has(k);
                return (
                  <div
                    key={k}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      gap: 10,
                      padding: '8px 10px',
                      borderRadius: 10,
                      border: '1px solid #e4eaf2',
                      background: '#fafbfc',
                      fontSize: 12,
                    }}
                  >
                    <div>
                      <b style={{ color: '#172033' }}>{rec.name}</b>
                      <div style={{ fontSize: 11, color: '#748096' }}>{rec.phone}</div>
                    </div>
                    <button
                      type="button"
                      className={opened ? 'secondary' : ''}
                      style={{ padding: '6px 12px', minHeight: 32, fontSize: 12 }}
                      onClick={() => handleSendIndividual(rec)}
                    >
                      {opened ? 'Open again' : 'Send WhatsApp'}
                    </button>
                  </div>
                );
              })}
            </div>

            <div className="app-dialog-actions">
              <button type="button" className="cancel" onClick={onClose}>
                Done
              </button>
            </div>
          </>
        )}
      </section>
    </div>,
    document.body
  );
}
