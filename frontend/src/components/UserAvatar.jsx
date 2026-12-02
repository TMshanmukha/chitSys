import React, { useState, useEffect } from 'react';
import { X } from 'lucide-react';
import ModalPortal from './ModalPortal';

/**
 * Reusable Customer/Member/Staff Avatar across website cards, lists & headers.
 * - Shows actual photo with crisp framing + optional click-to-zoom lightbox
 * - On missing photo or load error, renders gently animated Male / Female / Neutral SVG avatar
 */
export default function UserAvatar({
  photoUrl,
  name = '',
  gender = '',
  sizeClass = 'w-11 h-11',
  roundedClass = 'rounded-2xl',
  enableZoom = true,
}) {
  const [failed, setFailed] = useState(false);
  const [zoomOpen, setZoomOpen] = useState(false);

  useEffect(() => {
    setFailed(false);
  }, [photoUrl]);

  const cleanPhoto = typeof photoUrl === 'string' ? photoUrl.trim() : '';
  const hasPhoto = Boolean(cleanPhoto) && !failed;
  const normGender = String(gender || '').trim().toUpperCase();
  const isFemale = normGender === 'FEMALE' || normGender === 'F';
  const isMale = normGender === 'MALE' || normGender === 'M';

  const palette = isFemale
    ? 'from-pink-500/15 to-rose-500/10 text-pink-600 dark:text-pink-400 border-pink-200/70 dark:border-pink-800/50'
    : isMale
      ? 'from-blue-500/15 to-indigo-500/10 text-blue-600 dark:text-blue-400 border-blue-200/70 dark:border-blue-800/50'
      : 'from-indigo-500/15 to-purple-500/10 text-indigo-600 dark:text-indigo-400 border-indigo-200/70 dark:border-indigo-800/50';

  const handleClick = (e) => {
    if (enableZoom && hasPhoto) {
      e.stopPropagation();
      setZoomOpen(true);
    }
  };

  return (
    <>
      <div
        onClick={handleClick}
        title={enableZoom && hasPhoto ? `View photo of ${name || 'Customer'}` : name || undefined}
        className={`${sizeClass} ${roundedClass} bg-gradient-to-tr ${palette} border flex items-center justify-center overflow-hidden shrink-0 select-none ${
          enableZoom && hasPhoto ? 'cursor-zoom-in hover:scale-105 transition-transform' : ''
        }`}
      >
        {hasPhoto ? (
          <img
            src={cleanPhoto}
            alt={name || 'Photo'}
            className="w-full h-full object-cover"
            onError={() => setFailed(true)}
          />
        ) : (
          <svg
            viewBox="0 0 64 64"
            className="w-[74%] h-[74%] animate-pulse"
            style={{ animationDuration: '3.2s' }}
            aria-label={name || 'Avatar'}
          >
            {isFemale && (
              <path
                d="M17 39c0-11 6-22 15-22s15 11 15 22H17z"
                fill="currentColor"
                opacity="0.35"
              />
            )}
            {isMale && (
              <path
                d="M21 21c2-5 19-5 22 0-4-2-18-2-22 0z"
                fill="currentColor"
                opacity="0.45"
              />
            )}
            <circle cx="32" cy="23" r="10.5" fill="currentColor" opacity="0.88" />
            <path
              d="M14 55c2-11 9-16 18-16s16 5 18 16H14z"
              fill="currentColor"
              opacity="0.85"
            />
          </svg>
        )}
      </div>

      {zoomOpen && hasPhoto && (
        <ModalPortal>
          <div
            onClick={() => setZoomOpen(false)}
            className="fixed inset-0 z-[100] bg-black/80 backdrop-blur-sm flex items-center justify-center p-4"
          >
            <div
              onClick={(e) => e.stopPropagation()}
              className="relative max-w-lg w-full rounded-3xl overflow-hidden bg-slate-950 border border-white/15 shadow-2xl"
            >
              <button
                type="button"
                onClick={() => setZoomOpen(false)}
                className="absolute top-3 right-3 z-10 p-2 rounded-full bg-black/60 text-white hover:bg-black/80 cursor-pointer"
                aria-label="Close"
              >
                <X className="w-5 h-5" />
              </button>
              <img
                src={cleanPhoto}
                alt={name || 'Customer Photo'}
                className="w-full max-h-[75vh] object-contain bg-black"
              />
              {name && (
                <div className="px-4 py-2.5 text-center text-xs font-bold text-white/90 bg-slate-900/90">
                  {name}
                </div>
              )}
            </div>
          </div>
        </ModalPortal>
      )}
    </>
  );
}
