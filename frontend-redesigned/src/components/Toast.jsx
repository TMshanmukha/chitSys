import React, { useEffect } from 'react';
import { CheckCircle2, AlertCircle, Send, X } from 'lucide-react';

export default function Toast({
  title = 'Notification',
  message = '',
  type = 'success',
  onClose,
  duration = 4500,
}) {
  useEffect(() => {
    if (!message) return;
    const timer = setTimeout(() => {
      if (onClose) onClose();
    }, duration);
    return () => clearTimeout(timer);
  }, [message, duration, onClose]);

  if (!message) return null;

  const isSuccess = type === 'success';
  const isError = type === 'error';

  return (
    <div
      role="alert"
      className={`fixed top-5 right-4 sm:right-6 z-50 flex items-start gap-3 p-4 rounded-2xl bg-white border shadow-[0_14px_40px_rgba(24,39,65,0.14)] max-w-[calc(100vw-2rem)] sm:max-w-md ${
        isSuccess
          ? 'border-[#d5eee1]'
          : isError
          ? 'border-[#f7d6d8]'
          : 'border-[#dce7fb]'
      }`}
    >
      <div
        className={`p-2 rounded-xl shrink-0 ${
          isSuccess
            ? 'bg-[#effaf5] text-[#16845b]'
            : isError
            ? 'bg-[#fff0f0] text-[#b43f48]'
            : 'bg-[#edf3ff] text-[#2463c7]'
        }`}
      >
        {isSuccess ? (
          <CheckCircle2 className="w-5 h-5" />
        ) : isError ? (
          <AlertCircle className="w-5 h-5" />
        ) : (
          <Send className="w-5 h-5" />
        )}
      </div>

      <div className="flex-1 min-w-0 pr-1">
        <h4 className="text-xs font-bold uppercase tracking-wider text-[#18243a]">
          {title}
        </h4>
        <p className="text-xs text-[#5d687b] mt-0.5 leading-relaxed break-words">
          {message}
        </p>
      </div>

      <button
        type="button"
        onClick={onClose}
        className="p-1 rounded-lg text-[#748096] hover:bg-[#f0f3f8] shrink-0 cursor-pointer"
        aria-label="Close notification"
      >
        <X className="w-4 h-4" />
      </button>
    </div>
  );
}
