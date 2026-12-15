import { useEffect, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import { AlertCircle, Upload } from 'lucide-react';
import { ICEBREAKER_OPTIONS } from '../../constants/options';
import { SupabaseService } from '../../services/supabaseService';
import type { BackendMode, Profile } from '../../types';
import { APP_BACKGROUND_STYLE, CARD_SURFACE_STYLE } from '../../utils/styles';

interface ProfileSetupScreenProps {
  initialUser: Profile;
  backendMode: BackendMode;
  onSaveProfile: (profile: Profile) => Promise<void> | void;
  onCancel: (() => void) | null;
  onToast?: (msg: string) => void;
}

export function ProfileSetupScreen({
  initialUser,
  backendMode,
  onSaveProfile,
  onCancel,
  onToast,
}: ProfileSetupScreenProps) {
  const [displayName, setDisplayName] = useState(initialUser?.display_name || '');
  const [age, setAge] = useState<string | number>(initialUser?.age || 27);
  const [gender, setGender] = useState(initialUser?.gender || 'Woman');
  const [sexuality, setSexuality] = useState(initialUser?.sexuality || 'Straight');
  const [city, setCity] = useState(initialUser?.city || 'Brooklyn, NY');
  const [avatarUrl, setAvatarUrl] = useState(
    initialUser?.avatar_url ||
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80'
  );
  const [photoUrls, setPhotoUrls] = useState<string[]>(
    initialUser?.photo_urls?.slice(0, 5) || (initialUser?.avatar_url ? [initialUser.avatar_url] : [])
  );
  const [verificationStatus, setVerificationStatus] = useState<'unverified' | 'pending' | 'verified'>(
    initialUser?.verification_status || 'unverified'
  );
  const [verificationPhotoUrl, setVerificationPhotoUrl] = useState(initialUser?.verification_photo_url || '');
  const [bio, setBio] = useState(initialUser?.bio || '');
  const [selectedTags, setSelectedTags] = useState<string[]>(
    [initialUser?.icebreaker_1, initialUser?.icebreaker_2, initialUser?.icebreaker_3].filter(
      Boolean
    )
  );
  const [uploadingPhoto, setUploadingPhoto] = useState(false);
  const [saving, setSaving] = useState(false);
  const [cameraOpen, setCameraOpen] = useState(false);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  useEffect(() => {
    return () => {
      streamRef.current?.getTracks().forEach((track) => track.stop());
    };
  }, []);

  const trimmedBio = bio.trim();
  const bioLength = trimmedBio.length;
  const hasMinChars = bioLength >= 150;
  const hasBannedPhrase = /just ask|ig:|instagram|snapchat|@|whatsapp/i.test(trimmedBio);
  const isBioValid = hasMinChars && !hasBannedPhrase;
  const isAgeValid = Number(age) >= 18 && Number(age) <= 99;
  const areTagsValid = selectedTags.length === 3;
  const isFormValid =
    displayName.trim().length >= 2 &&
    isAgeValid &&
    isBioValid &&
    areTagsValid &&
    photoUrls.length >= 1;

  const toggleTag = (tag: string) => {
    if (selectedTags.includes(tag)) {
      setSelectedTags(selectedTags.filter((t) => t !== tag));
    } else if (selectedTags.length < 3) {
      setSelectedTags([...selectedTags, tag]);
    }
  };

  const stopVerificationCamera = () => {
    streamRef.current?.getTracks().forEach((track) => track.stop());
    streamRef.current = null;
    setCameraOpen(false);
  };

  const openVerificationCamera = async () => {
    if (!navigator.mediaDevices?.getUserMedia) {
      onToast?.('A front-facing camera is not available on this device.');
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'user' },
        audio: false,
      });
      streamRef.current = stream;
      setCameraOpen(true);
      requestAnimationFrame(() => {
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          void videoRef.current.play();
        }
      });
    } catch {
      onToast?.('Camera permission is required for photo verification.');
    }
  };

  const captureVerificationSelfie = async () => {
    const video = videoRef.current;
    if (!video || video.readyState < 2) {
      onToast?.('Camera is still starting. Try again.');
      return;
    }
    const canvas = document.createElement('canvas');
    canvas.width = video.videoWidth;
    canvas.height = video.videoHeight;
    const context = canvas.getContext('2d');
    if (!context) return;
    context.translate(canvas.width, 0);
    context.scale(-1, 1);
    context.drawImage(video, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/jpeg', 0.9));
    if (!blob) {
      onToast?.('Could not capture your selfie.');
      return;
    }

    const selfieUrl = URL.createObjectURL(blob);
    setVerificationPhotoUrl(selfieUrl);
    setVerificationStatus('pending');
    stopVerificationCamera();

    if (backendMode === 'cloud') {
      setUploadingPhoto(true);
      try {
        const file = new File([blob], `verification_${Date.now()}.jpg`, { type: 'image/jpeg' });
        const publicUrl = await SupabaseService.uploadAvatar(initialUser.id, file);
        setVerificationPhotoUrl(publicUrl);
        onToast?.('Verification selfie submitted for review.');
      } catch (err) {
        setVerificationStatus('unverified');
        onToast?.((err as Error).message || 'Verification upload failed');
      } finally {
        setUploadingPhoto(false);
      }
    } else {
      onToast?.('Selfie submitted for review.');
    }
  };

  const handlePhotoUpload = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (photoUrls.length >= 5) {
      onToast?.('You can upload up to 5 photos.');
      return;
    }
    if (backendMode !== 'cloud') {
      const localUrl = URL.createObjectURL(file);
      setPhotoUrls((current) => [...current, localUrl].slice(0, 5));
      setAvatarUrl((current) => current || localUrl);
      if (!avatarUrl) setAvatarUrl(localUrl);
      return;
    }
    setUploadingPhoto(true);
    try {
      const publicUrl = await SupabaseService.uploadAvatar(initialUser.id, file);
      setPhotoUrls((current) => [...current, publicUrl].slice(0, 5));
      setAvatarUrl((current) => current || publicUrl);
      onToast?.('Photo added!');
    } catch (err) {
      onToast?.((err as Error).message || 'Photo upload failed');
    } finally {
      setUploadingPhoto(false);
    }
  };

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (!isFormValid || saving) return;
    setSaving(true);
    try {
      await onSaveProfile({
        ...initialUser,
        display_name: displayName.trim(),
        age: Number(age),
        gender,
        sexuality,
        city: city.trim(),
        avatar_url: (photoUrls[0] || avatarUrl).trim(),
        photo_urls: photoUrls.length > 0 ? photoUrls : [avatarUrl.trim()].filter(Boolean),
        verification_status: verificationStatus,
        verification_photo_url: verificationPhotoUrl || undefined,
        bio: trimmedBio,
        icebreaker_1: selectedTags[0],
        icebreaker_2: selectedTags[1],
        icebreaker_3: selectedTags[2],
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <div
      className="min-h-screen text-[#FAF8F5] py-8 px-4 sm:px-8"
      style={APP_BACKGROUND_STYLE}
    >
      <div className="max-w-2xl mx-auto space-y-6">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2.5">
            <div className="w-3 h-3 rounded-full bg-amber-400 shadow-[0_0_10px_rgba(251,191,36,0.6)]" />
            <span className="font-black tracking-[0.22em] text-base text-white">FLOAT</span>
          </div>
          {onCancel && (
            <button
              type="button"
              onClick={onCancel}
              className="text-xs font-semibold text-slate-400 hover:text-white"
            >
              Cancel
            </button>
          )}
        </div>

        <form
          onSubmit={handleSubmit}
          className="rounded-[1.75rem] p-6 sm:p-8 shadow-[0_20px_50px_rgba(0,0,0,0.65)] border border-white/[0.12] space-y-6"
          style={CARD_SURFACE_STYLE}
        >
          <div>
            <h1 className="text-2xl font-extrabold tracking-tight text-white">Strict Profile Gate</h1>
            <p className="text-sm text-slate-400 mt-1">
              FLOAT requires a 150-character bio and 3 mandatory icebreakers before entering the daily pool.
            </p>
          </div>

          {/* Photo upload + preview */}
          <div className="space-y-3">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-xs font-bold uppercase tracking-wider text-slate-300">Profile Photos</p>
                <p className="mt-1 text-[11px] text-slate-400">Add 1–5 clear, recent photos.</p>
              </div>
              <span className="rounded-full border border-white/10 bg-white/[0.05] px-2.5 py-1 text-xs text-slate-300">{photoUrls.length}/5</span>
            </div>
            <div className="grid grid-cols-5 gap-2">
              {Array.from({ length: 5 }).map((_, index) => (
                <div key={index} className="relative aspect-[4/5] overflow-hidden rounded-xl border border-white/10 bg-slate-900">
                  {photoUrls[index] ? (
                    <>
                      <img src={photoUrls[index]} alt={`Profile photo ${index + 1}`} className="h-full w-full object-cover" />
                      <button
                        type="button"
                        onClick={() => setPhotoUrls((current) => current.filter((_, i) => i !== index))}
                        className="absolute right-1 top-1 rounded-full bg-black/75 px-1.5 py-0.5 text-[10px] text-white"
                        aria-label={`Remove photo ${index + 1}`}
                      >
                        ×
                      </button>
                    </>
                  ) : (
                    <label className="flex h-full cursor-pointer items-center justify-center text-slate-500 hover:text-amber-300">
                      <Upload className="h-5 w-5" />
                      <input type="file" accept="image/*" onChange={handlePhotoUpload} className="hidden" />
                    </label>
                  )}
                </div>
              ))}
            </div>
            <div className="flex items-center justify-between gap-3 rounded-2xl border border-white/10 bg-white/[0.03] p-3">
              <div>
                <p className="text-xs font-bold text-white">Photo verification</p>
                <p className="mt-0.5 text-[11px] text-slate-400">
                  {verificationStatus === 'verified' ? 'Verified — blue check enabled' : verificationStatus === 'pending' ? 'Submitted — awaiting review' : 'Take a live selfie for identity review'}
                </p>
              </div>
              {verificationStatus !== 'verified' && (
                <button type="button" onClick={openVerificationCamera} disabled={uploadingPhoto} className="shrink-0 rounded-xl border border-sky-400/30 bg-sky-500/10 px-3 py-2 text-xs font-bold text-sky-200">
                  {verificationStatus === 'pending' ? 'Update selfie' : 'Verify'}
                </button>
              )}
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-1.5">
                Display Name
              </label>
              <input
                type="text"
                value={displayName}
                onChange={(e) => setDisplayName(e.target.value)}
                className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white px-4 py-2.5 text-sm focus:outline-none focus:border-amber-400/60"
              />
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-1.5">
                Age (18+)
              </label>
              <input
                type="number"
                min={18}
                max={99}
                value={age}
                onChange={(e) => setAge(e.target.value)}
                className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white px-4 py-2.5 text-sm focus:outline-none focus:border-amber-400/60"
              />
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-1.5">
                Gender
              </label>
              <select
                value={gender}
                onChange={(e) => setGender(e.target.value)}
                className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white px-4 py-2.5 text-sm focus:outline-none focus:border-amber-400/60"
              >
                <option>Woman</option>
                <option>Man</option>
                <option>Non-binary</option>
              </select>
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-1.5">
                Sexuality
              </label>
              <select
                value={sexuality}
                onChange={(e) => setSexuality(e.target.value)}
                className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white px-4 py-2.5 text-sm focus:outline-none focus:border-amber-400/60"
              >
                <option>Straight</option>
                <option>Gay</option>
                <option>Lesbian</option>
                <option>Bisexual</option>
                <option>Queer</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block text-xs font-bold uppercase tracking-wider text-slate-400 mb-1.5">
              City
            </label>
            <input
              type="text"
              value={city}
              onChange={(e) => setCity(e.target.value)}
              className="w-full rounded-2xl border border-white/15 bg-[#090D16] text-white px-4 py-2.5 text-sm focus:outline-none focus:border-amber-400/60"
            />
          </div>

          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <label className="block text-xs font-bold uppercase tracking-wider text-slate-400">
                Bio (Minimum 150 Characters • No Social Handles)
              </label>
              <span
                className={`text-xs font-mono font-bold px-2.5 py-0.5 rounded-full ${
                  isBioValid
                    ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-400/30'
                    : 'bg-[#FF4D2D]/20 text-[#FF7A63] border border-[#FF4D2D]/35'
                }`}
              >
                {bioLength} / 150
              </span>
            </div>

            <textarea
              rows={4}
              value={bio}
              onChange={(e) => setBio(e.target.value)}
              placeholder="Write something specific about your weekends, niche obsessions, or ideal first date..."
              className={`w-full rounded-2xl border p-4 text-sm bg-[#090D16] text-white placeholder-slate-500 focus:outline-none ${
                isBioValid
                  ? 'border-emerald-400/60 focus:border-emerald-400'
                  : 'border-[#FF4D2D]/50 focus:border-[#FF4D2D]'
              }`}
            />

            {hasBannedPhrase && (
              <p className="text-xs text-[#FF7A63] font-semibold flex items-center gap-1.5">
                <AlertCircle className="w-3.5 h-3.5" />
                <span>Social handles and “just ask” are banned on FLOAT.</span>
              </p>
            )}
          </div>

          <div className="space-y-2.5">
            <div className="flex items-center justify-between">
              <label className="block text-xs font-bold uppercase tracking-wider text-slate-400">
                Select Exactly 3 Icebreakers
              </label>
              <span
                className={`text-xs font-bold px-2.5 py-0.5 rounded-full ${
                  areTagsValid
                    ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-400/30'
                    : 'bg-[#FF4D2D]/20 text-[#FF7A63] border border-[#FF4D2D]/35'
                }`}
              >
                {selectedTags.length} / 3 Selected
              </span>
            </div>

            <div className="flex flex-wrap gap-2">
              {ICEBREAKER_OPTIONS.map((tag) => {
                const active = selectedTags.includes(tag);
                return (
                  <button
                    key={tag}
                    type="button"
                    onClick={() => toggleTag(tag)}
                    className={`text-xs font-semibold px-3.5 py-2 rounded-full border transition ${
                      active
                        ? 'bg-amber-400 text-[#07090F] font-bold border-amber-300'
                        : 'bg-white/[0.04] text-slate-300 border-white/10 hover:bg-white/[0.09]'
                    }`}
                  >
                    {tag}
                  </button>
                );
              })}
            </div>
          </div>

          <button
            type="submit"
            disabled={!isFormValid || saving || uploadingPhoto}
            className="w-full py-4 rounded-2xl bg-gradient-to-r from-[#FF4D2D] to-orange-500 hover:brightness-110 disabled:from-slate-800 disabled:to-slate-800 disabled:text-slate-500 text-white font-black text-xs uppercase tracking-widest transition"
          >
            {saving
              ? 'Saving Profile...'
              : isFormValid
              ? 'Save Profile & Enter FLOAT'
              : 'Complete Bio (150+ chars) & 3 Tags'}
          </button>
        </form>
      </div>
      {cameraOpen && (
        <div className="fixed inset-0 z-[80] flex items-center justify-center bg-black/85 p-4">
          <div className="w-full max-w-md overflow-hidden rounded-[1.75rem] border border-white/15 bg-[#090D16] p-4 shadow-2xl">
            <div className="mb-3 flex items-center justify-between">
              <div>
                <p className="text-sm font-black text-white">Take verification selfie</p>
                <p className="mt-0.5 text-[11px] text-slate-400">Face the camera and ensure good lighting.</p>
              </div>
              <button type="button" onClick={stopVerificationCamera} className="rounded-full px-3 py-1 text-sm text-slate-300 hover:bg-white/10">Close</button>
            </div>
            <video ref={videoRef} muted playsInline className="aspect-[4/5] w-full -scale-x-100 rounded-2xl bg-slate-950 object-cover" />
            <button type="button" onClick={captureVerificationSelfie} className="mt-4 w-full rounded-2xl bg-sky-500 px-4 py-3 text-sm font-black text-white">
              Capture Selfie
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
