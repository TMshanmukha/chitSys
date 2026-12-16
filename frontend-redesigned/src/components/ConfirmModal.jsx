import React, { useEffect } from 'react';
import { createPortal } from 'react-dom';
import {
  AlertTriangle,
  LogOut,
  ShieldAlert,
  CheckCircle2,
  X,
  Loader2,
  HelpCircle,
} from 'lucide-react';

export default function ConfirmModal({
  isOpen,
  onClose,
  onCancel,
  onConfirm,
  title = 'Are you sure?',
  message = 'Please confirm if you want to proceed with this action.',
  confirmLabel,
  confirmText,
  cancelLabel,
  cancelText,
  variant = 'danger',
  icon: CustomIcon,
  isLoading = false,
  subtext,
}) {
  const handleDismiss = onClose || onCancel || (() => {});
  const finalConfirmLabel = confirmLabel || confirmText || 'Continue';
  const finalCancelLabel = cancelLabel || cancelText || 'Cancel';

  useEffect(() => {
    const handleKeyDown = (e) => {
      if (e.key === 'Escape' && isOpen && !isLoading) {
        handleDismiss();
      }
    };
    if (isOpen) {
      window.addEventListener('keydown', handleKeyDown);
      document.body.style.overflow = 'hidden';
    }
    return () => {
      window.removeEventListener('keydown', handleKeyDown);
      document.body.style.overflow = 'unset';
    };
  }, [isOpen, isLoading, handleDismiss]);

  if (!isOpen) return null;

  const variantStyles = {
    danger: {
      bgIcon: 'bg-[#fff0f0] text-[#b43f48] border border-[#f7d6d8]',
      btn: 'bg-[#c34848] hover:bg-[#ad3a3a] text-white',
      defaultIcon: LogOut,
    },
    warning: {
      bgIcon: 'bg-[#fff8e8] text-[#775b18] border border-[#f4e2b4]',
      btn: 'bg-[#b57b14] hover:bg-[#9c6910] text-white',
      defaultIcon: AlertTriangle,
    },
    primary: {
      bgIcon: 'bg-[#edf3ff] text-[#2463c7] border border-[#dce7fb]',
      btn: 'bg-[#2463c7] hover:bg-[#1d54af] text-white',
      defaultIcon: ShieldAlert,
    },
    info: {
      bgIcon: 'bg-[#edf3ff] text-[#2463c7] border border-[#dce7fb]',
      btn: 'bg-[#2463c7] hover:bg-[#1d54af] text-white',
      defaultIcon: HelpCircle,
    },
    success: {
      bgIcon: 'bg-[#effaf5] text-[#16845b] border border-[#d5eee1]',
      btn: 'bg-[#16845b] hover:bg-[#116f4c] text-white',
      defaultIcon: CheckCircle2,
    },
  };

  const currentVariant = variantStyles[variant] || variantStyles.primary;
  const IconComponent = CustomIcon || currentVariant.defaultIcon || HelpCircle;

  return createPortal(
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="confirm-modal-title"
      className="fixed inset-0 z-[9999] flex items-center justify-center p-4 bg-[#14233d]/45 overflow-y-auto"
      onClick={() => {
        if (!isLoading) handleDismiss();
      }}
    >
      <div
        className="w-full max-w-md bg-white rounded-[20px] border border-[#e2e9f3] shadow-[0_24px_70px_rgba(20,35,61,0.22)] overflow-hidden my-auto max-h-[90vh] flex flex-col"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="p-6 flex-1 overflow-y-auto min-h-0">
          <div className="flex items-start gap-4">
            <div
              className={`w-11 h-11 rounded-xl flex items-center justify-center shrink-0 ${currentVariant.bgIcon}`}
            >
              <IconComponent className="w-5 h-5" />
            </div>

            <div className="flex-1 min-w-0">
              <div className="flex items-center justify-between gap-2">
                <h3
                  id="confirm-modal-title"
                  className="text-base sm:text-lg font-bold text-[#18243a]"
                >
                  {title}
                </h3>
                <button
                  type="button"
                  onClick={handleDismiss}
                  disabled={isLoading}
                  aria-label="Close dialog"
                  className="p-1.5 rounded-lg text-[#748096] hover:bg-[#f0f3f8] cursor-pointer"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              <p className="mt-2 text-xs sm:text-sm text-[#617087] leading-relaxed">
                {message}
              </p>

              {subtext && (
                <div className="mt-3 p-3 rounded-xl bg-[#f9fbfe] border border-[#e7edf5] text-xs text-[#44536a]">
                  {subtext}
                </div>
              )}
            </div>
          </div>
        </div>

        <div className="px-6 py-4 bg-[#fafbfd] border-t border-[#edf0f5] flex items-center justify-end gap-2.5 shrink-0">
          <button
            type="button"
            id="confirm-modal-cancel-btn"
            onClick={handleDismiss}
            disabled={isLoading}
            className="cm-btn-secondary"
          >
            {finalCancelLabel}
          </button>

          <button
            type="button"
            id="confirm-modal-submit-btn"
            onClick={onConfirm}
            disabled={isLoading}
            className={`px-4 py-2 rounded-[10px] text-xs sm:text-sm font-semibold flex items-center gap-2 cursor-pointer ${currentVariant.btn} disabled:opacity-50 disabled:cursor-not-allowed`}
          >
            {isLoading ? (
              <>
                <Loader2 className="w-4 h-4" />
                <span>Processing...</span>
              </>
            ) : (
              <span>{finalConfirmLabel}</span>
            )}
          </button>
        </div>
      </div>
    </div>,
    document.body
  );
}
