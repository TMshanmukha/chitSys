import React, { useState, useRef, useEffect } from 'react';
import { Camera, Image as ImageIcon, Loader2, Trash2, X } from 'lucide-react';
import UserAvatar from './UserAvatar';
import ModalPortal from './ModalPortal';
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
  const [cameraOpen, setCameraOpen] = useState(false);
  const [cameraError, setCameraError] = useState('');
  const videoRef = useRef(null);
  const streamRef = useRef(null);
  const fallbackCameraInputRef = useRef(null);

  const stopCameraStream = () => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
  };

  useEffect(() => () => stopCameraStream(), []);

  const uploadSelectedFile = async (file) => {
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

  const handleFileSelected = async (e) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    await uploadSelectedFile(file);
  };

  const handleOpenCamera = async () => {
    if (uploading) return;
    setCameraError('');
    if (!navigator?.mediaDevices?.getUserMedia) {
      fallbackCameraInputRef.current?.click();
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { ideal: 'environment' } },
        audio: false,
      });
      streamRef.current = stream;
      setCameraOpen(true);
      requestAnimationFrame(() => {
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          videoRef.current.play().catch(() => {});
        }
      });
    } catch (err) {
      setCameraError('Camera access was denied or no camera was found.');
      fallbackCameraInputRef.current?.click();
    }
  };

  const handleCloseCamera = () => {
    stopCameraStream();
    setCameraOpen(false);
    setCameraError('');
  };

  const handleCapturePhoto = async () => {
    const video = videoRef.current;
    if (!video || !video.videoWidth || !video.videoHeight) return;
    const canvas = document.createElement('canvas');
    canvas.width = video.videoWidth;
    canvas.height = video.videoHeight;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.drawImage(video, 0, 0, canvas.width, canvas.height);

    handleCloseCamera();

    const blob = await new Promise((resolve) => canvas.toBlob(resolve, 'image/jpeg', 0.9));
    if (blob) {
      const file = new File([blob], `camera_${Date.now()}.jpg`, { type: 'image/jpeg' });
      await uploadSelectedFile(file);
    }
  };

  return (
    <div className="space-y-2">
      <div
        className={`flex items-center gap-3 ${
          compact ? 'p-2 rounded-xl' : 'p-3 rounded-2xl'
        } bg-[#f8f9fb] border border-[#e6eaf0]`}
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
              } font-bold text-[#18243a] block`}
            >
              {label}
            </span>
            {uploading && (
              <span className="text-[10px] font-semibold text-[#2463c7]">
                Uploading...
              </span>
            )}
          </div>

          <div className="flex items-center gap-1.5 flex-wrap">
            <label
              className={`inline-flex items-center gap-1 ${
                compact ? 'px-2 py-0.5 text-[10px]' : 'px-2.5 py-1.5 text-[11px]'
              } rounded-lg bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] font-bold cursor-pointer hover:bg-[#dce8fe] transition-colors ${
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

            <button
              type="button"
              disabled={uploading}
              onClick={handleOpenCamera}
              className={`inline-flex items-center gap-1 ${
                compact ? 'px-2 py-0.5 text-[10px]' : 'px-2.5 py-1.5 text-[11px]'
              } rounded-lg bg-white text-[#18243a] border border-[#dce3ed] font-bold cursor-pointer hover:bg-slate-50 transition-colors ${
                uploading ? 'opacity-50 pointer-events-none' : ''
              }`}
            >
              <Camera className={compact ? 'w-3 h-3' : 'w-3.5 h-3.5'} />
              <span>Camera</span>
            </button>
            <input
              ref={fallbackCameraInputRef}
              type="file"
              accept="image/*"
              capture="environment"
              disabled={uploading}
              onChange={handleFileSelected}
              className="hidden"
            />

            {value && !uploading && (
              <button
                type="button"
                onClick={() => {
                  setLocalError('');
                  if (onChange) onChange('');
                }}
                className="p-1.5 rounded-lg text-[#c34848] hover:bg-[#fdf2f2] text-[11px] font-bold cursor-pointer"
                title="Remove photo"
              >
                <Trash2 className={compact ? 'w-3 h-3' : 'w-3.5 h-3.5'} />
              </button>
            )}
          </div>

          {localError && !onError && (
            <p className="text-[11px] font-medium text-[#c34848]">
              {localError}
            </p>
          )}
          {cameraError && (
            <p className="text-[11px] font-medium text-[#748096]">
              {cameraError}
            </p>
          )}
        </div>
      </div>

      {cameraOpen && (
        <ModalPortal id="camera-capture-modal" isOpen={cameraOpen} onClose={handleCloseCamera}>
          <div className="bg-white border border-[#e6eaf0] rounded-2xl max-w-md w-full p-4 space-y-3 shadow-2xl">
            <div className="flex items-center justify-between">
              <h4 className="text-sm font-bold text-[#18243a]">Take Photo</h4>
              <button
                type="button"
                onClick={handleCloseCamera}
                className="p-1.5 rounded-lg text-[#748096] hover:bg-slate-100 cursor-pointer"
                aria-label="Close camera"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="rounded-xl overflow-hidden bg-slate-950 aspect-video flex items-center justify-center">
              <video ref={videoRef} autoPlay playsInline muted className="w-full h-full object-cover" />
            </div>
            <div className="flex items-center justify-end gap-2">
              <button type="button" onClick={handleCloseCamera} className="cm-btn-secondary text-xs">
                Cancel
              </button>
              <button type="button" onClick={handleCapturePhoto} className="cm-btn-primary text-xs">
                <Camera className="w-3.5 h-3.5" />
                <span>Capture &amp; Upload</span>
              </button>
            </div>
          </div>
        </ModalPortal>
      )}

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
