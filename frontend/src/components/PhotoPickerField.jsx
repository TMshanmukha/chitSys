import React, { useState } from 'react';
import { Camera, Image as ImageIcon, Loader2, Trash2 } from 'lucide-react';
import UserAvatar from './UserAvatar';
import { uploadPhotoFile } from '../utils/imageUtils';

const GENDER_OPTIONS = [
  { value: 'MALE', label: 'Male' },
  { value: 'FEMALE', label: 'Female' },
  { value: 'OTHER', label: 'Other' },
];

/**
 * Shared photo uploader (Gallery + Camera -> Cloudinary CDN URL) + optional Gender selector.
 */
export default function PhotoPickerField({
  value = '',
  name = '',
  gender = '',
  onChange,
  onGenderChange,
  onError,
  onUploadingChange,
  label = 'Photo',
  folder,
  compact = false,
}) {
  const [uploading, setUploading] = useState(false);
  const [localError, setLocalError] = useState('');

  const handleFileSelected = async (e) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;

    setLocalError('');
    if (onError) onError('');
    setUploading(true);
    if (onUploadingChange) onUploadingChange(true);

    try {
      const uploaded = await uploadPhotoFile(file, { folder });
      if (uploaded?.url && onChange) {
        onChange(uploaded.url);
      }
    } catch (err) {
      const msg = err?.message || 'Failed to upload image.';
      setLocalError(msg);
      if (onError) onError(msg);
    } finally {
      setUploading(false);
      if (onUploadingChange) onUploadingChange(false);
    }
  };

  return (
    <div className="space-y-2">
      <div
        className={`flex items-center gap-3 ${
          compact ? 'p-2 rounded-xl' : 'p-3 rounded-2xl'
        } bg-slate-50 dark:bg-slate-900/60 border border-slate-200 dark:border-white/10`}
      >
        <div className="relative shrink-0">
          <UserAvatar
            photoUrl={value}
            name={name}
            gender={gender}
            sizeClass={compact ? 'w-11 h-11' : 'w-14 h-14'}
            roundedClass={compact ? 'rounded-xl' : 'rounded-2xl'}
            enableZoom={Boolean(value) && !uploading}
          />
          {uploading && (
            <div className="absolute inset-0 rounded-2xl bg-slate-900/60 flex items-center justify-center">
              <Loader2 className="w-5 h-5 text-white animate-spin" />
            </div>
          )}
        </div>

        <div className="flex-1 min-w-0 space-y-1.5">
          <div className="flex items-center justify-between gap-2">
            <span
              className={`${
                compact ? 'text-[10px]' : 'text-xs'
              } font-bold text-slate-700 dark:text-slate-300 block`}
            >
              {label}
            </span>
            {uploading && (
              <span className="text-[10px] font-semibold text-indigo-600 dark:text-indigo-400">
                Uploading...
              </span>
            )}
          </div>

          <div className="flex items-center gap-1.5 flex-wrap">
            <label
              className={`inline-flex items-center gap-1 ${
                compact ? 'px-2 py-0.5 text-[10px]' : 'px-2.5 py-1.5 text-[11px]'
              } rounded-lg bg-indigo-50 dark:bg-indigo-950/60 text-indigo-700 dark:text-indigo-300 border border-indigo-200 dark:border-indigo-800 font-bold cursor-pointer hover:bg-indigo-100 transition-colors ${
                uploading ? 'opacity-50 pointer-events-none' : ''
              }`}
            >
              <ImageIcon className={compact ? 'w-3 h-3' : 'w-3.5 h-3.5'} />
              <span>Gallery</span>
              <input
                type="file"
                accept="image/*"
                disabled={uploading}
                onChange={handleFileSelected}
                className="hidden"
              />
            </label>

            <label
              className={`inline-flex items-center gap-1 ${
                compact ? 'px-2 py-0.5 text-[10px]' : 'px-2.5 py-1.5 text-[11px]'
              } rounded-lg bg-emerald-50 dark:bg-emerald-950/60 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-800 font-bold cursor-pointer hover:bg-emerald-100 transition-colors ${
                uploading ? 'opacity-50 pointer-events-none' : ''
              }`}
            >
              <Camera className={compact ? 'w-3 h-3' : 'w-3.5 h-3.5'} />
              <span>Camera</span>
              <input
                type="file"
                accept="image/*"
                capture="environment"
                disabled={uploading}
                onChange={handleFileSelected}
                className="hidden"
              />
            </label>

            {value && !uploading && (
              <button
                type="button"
                onClick={() => {
                  setLocalError('');
                  if (onChange) onChange('');
                }}
                className="p-1.5 rounded-lg text-rose-500 hover:bg-rose-50 dark:hover:bg-rose-950/40 text-[11px] font-bold cursor-pointer"
                title="Remove photo"
              >
                <Trash2 className={compact ? 'w-3 h-3' : 'w-3.5 h-3.5'} />
              </button>
            )}
          </div>

          {localError && (
            <p className="text-[11px] font-medium text-rose-600 dark:text-rose-400">
              {localError}
            </p>
          )}
        </div>
      </div>

      {onGenderChange && (
        <div className="flex items-center gap-1.5 flex-wrap">
          <span className="text-[11px] font-bold text-slate-600 dark:text-slate-400 mr-1">
            Gender:
          </span>
          {GENDER_OPTIONS.map((opt) => {
            const active = String(gender || '').toUpperCase() === opt.value;
            return (
              <button
                key={opt.value}
                type="button"
                onClick={() => onGenderChange(active ? '' : opt.value)}
                className={`px-2.5 py-1 rounded-lg text-[11px] font-bold border transition-colors cursor-pointer ${
                  active
                    ? 'bg-indigo-600 text-white border-indigo-600 shadow-xs'
                    : 'bg-white dark:bg-slate-900 text-slate-600 dark:text-slate-300 border-slate-200 dark:border-white/10 hover:bg-slate-100 dark:hover:bg-slate-800'
                }`}
              >
                {opt.label}
              </button>
            );
          })}
        </div>
      )}
    </div>
  );
}
