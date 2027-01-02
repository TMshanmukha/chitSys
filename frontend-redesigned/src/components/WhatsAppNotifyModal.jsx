import React, { useState, useEffect } from 'react';
import { createPortal } from 'react-dom';
import { MessageCircle, Copy, Check, ExternalLink, X } from 'lucide-react';
import { buildWhatsAppUrl } from '../utils/whatsappUtils';

/**
 * Clean Apple-light WhatsApp message review & launch dialog.
 * Allows reviewing/editing the message, 1-click copy, or opening WhatsApp cleanly.
 */
export default function WhatsAppNotifyModal({ isOpen, onClose, recipients = [] }) {
  const [stage, setStage] = useState('CONFIRM'); // 'CONFIRM' | 'REMAINING'
  const [sentIds, setSentIds] = useState(new Set());
  const [editedMessage, setEditedMessage] = useState('');
  const [copied, setCopied] = useState(false);

  const validRecipients = (recipients || []).filter((r) => Boolean(buildWhatsAppUrl(r.phone, r.message)));
  const first = validRecipients[0];

  useEffect(() => {
    if (isOpen) {
      setStage('CONFIRM');
      setSentIds(new Set());
      setCopied(false);
      setEditedMessage(validRecipients[0]?.message || '');
    }
  }, [isOpen, recipients]);

  if (!isOpen || validRecipients.length === 0) return null;

  const remaining = validRecipients.slice(1);
  const currentMessage = editedMessage || first.message || '';

  const handleContinue = () => {
    const firstUrl = buildWhatsAppUrl(first.phone, currentMessage);
    if (firstUrl) {
      window.open(firstUrl, '_blank', 'noopener,noreferrer');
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
      window.open(url, '_blank', 'noopener,noreferrer');
      setSentIds((prev) => new Set([...prev, rec.key || rec.phone]));
    }
  };

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(currentMessage);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      // Fallback ignored if clipboard permission denied
    }
  };

  return createPortal(
    <div className="app-dialog-backdrop" onClick={onClose}>
      <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="app-dialog-head">
          <div className="app-dialog-head-left">
            <div className="app-dialog-mark whatsapp">
              <MessageCircle size={18} />
            </div>
            <div className="app-dialog-title-wrap">
              <h3>{stage === 'CONFIRM' ? 'WhatsApp Message' : 'WhatsApp Chats Ready'}</h3>
              <div className="app-dialog-sub">
                {validRecipients.length === 1
                  ? `${first.name || 'Member'} · ${first.phone}`
                  : `${validRecipients.length} recipients ready`}
              </div>
            </div>
          </div>
          <button type="button" className="app-dialog-close" onClick={onClose} aria-label="Close">
            <X size={16} />
          </button>
        </div>

        {stage === 'CONFIRM' ? (
          <>
            <div className="app-dialog-wa-preview">
              <div className="app-dialog-wa-label">
                <span>Message Preview</span>
                <button
                  type="button"
                  className="secondary"
                  style={{ minHeight: 26, padding: '3px 9px', fontSize: 11, borderRadius: 8, display: 'inline-flex', alignItems: 'center', gap: 4 }}
                  onClick={handleCopy}
                >
                  {copied ? <><Check size={12} /> Copied</> : <><Copy size={12} /> Copy</>}
                </button>
              </div>
              <textarea
                rows={8}
                className="app-dialog-wa-textarea"
                aria-label="WhatsApp message text"
                value={editedMessage}
                onChange={(e) => setEditedMessage(e.target.value)}
              />
            </div>

            {validRecipients.length > 1 && (
              <div className="app-dialog-message" style={{ marginTop: 10, fontSize: 12 }}>
                First opens chat for <b>{first.name}</b>; remaining {remaining.length} recipient(s) can be opened right after without browser popup blocking.
              </div>
            )}

            <div className="app-dialog-actions">
              <button type="button" className="cancel" onClick={onClose}>
                Cancel
              </button>
              <button
                type="button"
                className="whatsapp-btn"
                style={{ display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 6 }}
                onClick={handleContinue}
              >
                <ExternalLink size={14} />
                Open WhatsApp
              </button>
            </div>
          </>
        ) : (
          <>
            <div className="app-dialog-message">
              Chat opened for <b>{first.name}</b>. Open each remaining recipient below:
            </div>

            <div className="app-dialog-recipient-list">
              {remaining.map((rec, idx) => {
                const k = rec.key || rec.phone || idx;
                const opened = sentIds.has(k);
                return (
                  <div key={k} className="app-dialog-recipient-row">
                    <div style={{ minWidth: 0 }}>
                      <b style={{ color: '#172033', display: 'block' }}>{rec.name}</b>
                      <div style={{ fontSize: 11, color: '#566378' }}>{rec.phone}</div>
                    </div>
                    <button
                      type="button"
                      className={opened ? 'secondary' : 'whatsapp-btn'}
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
