import { useEffect, useState } from 'react';
import { ArrowLeft, Save } from 'lucide-react';
import { SupabaseService } from '../../services/supabaseService';
import type { AppSettings, BackendMode } from '../../types';
import { APP_BACKGROUND_STYLE, CARD_SURFACE_STYLE } from '../../utils/styles';

interface AppSettingsScreenProps {
  userId: string;
  backendMode: BackendMode;
  onClose: () => void;
  onToast: (message: string) => void;
}

const DEFAULT_SETTINGS: AppSettings = {
  min_age: 18,
  max_age: 60,
  max_distance_km: 50,
  strict_orientation: true,
  sound_enabled: true,
  haptics_enabled: true,
  reckoning_reminders: true,
};

export function AppSettingsScreen({
  userId,
  backendMode,
  onClose,
  onToast,
}: AppSettingsScreenProps) {
  const [settings, setSettings] = useState<AppSettings>(DEFAULT_SETTINGS);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (backendMode === 'cloud') {
      SupabaseService.getUserSettings(userId)
        .then((remote) => {
          if (remote) setSettings(remote);
        })
        .catch(() => {});
      return;
    }
    try {
      const cached = localStorage.getItem('float_app_settings_v1');
      if (cached) setSettings({ ...DEFAULT_SETTINGS, ...JSON.parse(cached) });
    } catch {}
  }, [backendMode, userId]);

  const update = <K extends keyof AppSettings>(key: K, value: AppSettings[K]) =>
    setSettings((current) => ({ ...current, [key]: value }));

  const save = async () => {
    if (settings.min_age > settings.max_age) {
      onToast('Minimum age cannot be greater than maximum age.');
      return;
    }
    setSaving(true);
    try {
      if (backendMode === 'cloud') {
        await SupabaseService.upsertUserSettings(userId, settings);
      } else {
        localStorage.setItem('float_app_settings_v1', JSON.stringify(settings));
      }
      onToast('App settings saved.');
      onClose();
    } catch (error) {
      onToast((error as Error).message || 'Failed to save settings');
    } finally {
      setSaving(false);
    }
  };

  const enableNotifications = async () => {
    if (!('Notification' in window)) {
      onToast('Notifications are not supported by this browser.');
      return;
    }
    const permission = await Notification.requestPermission();
    if (permission === 'granted') {
      update('reckoning_reminders', true);
      onToast('Notifications enabled.');
    } else {
      update('reckoning_reminders', false);
      onToast('Notification permission was not granted.');
    }
  };

  return (
    <div className="min-h-screen px-4 py-6" style={APP_BACKGROUND_STYLE}>
      <div className="max-w-xl mx-auto space-y-4">
        <button type="button" onClick={onClose} className="inline-flex items-center gap-2 text-sm text-slate-300">
          <ArrowLeft className="w-4 h-4" /> Back
        </button>
        <div className="rounded-[1.75rem] border border-white/[0.12] p-5 sm:p-6 space-y-5" style={CARD_SURFACE_STYLE}>
          <div>
            <h1 className="text-xl font-black text-white">App Settings</h1>
            <p className="text-xs text-slate-400 mt-1">Control discovery, orientation, and notifications.</p>
          </div>
          <label className="block text-xs text-slate-300">
            Age range: <strong className="text-amber-300">{settings.min_age}–{settings.max_age}</strong>
          </label>
          <div className="grid grid-cols-2 gap-3">
            <input type="number" min={18} max={99} value={settings.min_age} onChange={(e) => update('min_age', Number(e.target.value))}
              className="rounded-xl border border-white/15 bg-[#090D16] px-3 py-2.5 text-sm text-white" />
            <input type="number" min={18} max={99} value={settings.max_age} onChange={(e) => update('max_age', Number(e.target.value))}
              className="rounded-xl border border-white/15 bg-[#090D16] px-3 py-2.5 text-sm text-white" />
          </div>
          <label className="block space-y-2 text-xs text-slate-300">
            <span>Maximum distance: <strong className="text-amber-300">{settings.max_distance_km} km</strong></span>
            <input type="range" min={5} max={500} step={5} value={settings.max_distance_km}
              onChange={(e) => update('max_distance_km', Number(e.target.value))} className="w-full accent-amber-400" />
          </label>
          {([
            ['strict_orientation', 'Strict orientation matching'],
            ['sound_enabled', 'Sounds'],
            ['haptics_enabled', 'Haptic feedback'],
            ['reckoning_reminders', 'Reckoning reminders'],
          ] as Array<[keyof AppSettings, string]>).map(([key, label]) => (
            <label key={key} className="flex items-center justify-between gap-3 text-sm text-white">
              <span>{label}</span>
              <input type="checkbox" checked={Boolean(settings[key])}
                onChange={(e) => update(key, e.target.checked)} className="h-4 w-4 accent-amber-400" />
            </label>
          ))}
          <button type="button" onClick={enableNotifications} className="w-full rounded-2xl border border-sky-400/25 bg-sky-500/10 px-4 py-3 text-sm font-bold text-sky-200">
            Enable Browser Notifications
          </button>
          <button type="button" disabled={saving} onClick={save}
            className="w-full inline-flex items-center justify-center gap-2 rounded-2xl bg-amber-400 py-3 text-sm font-black text-[#07090F] disabled:opacity-50">
            <Save className="w-4 h-4" /> {saving ? 'Saving...' : 'Save Settings'}
          </button>
        </div>
      </div>
    </div>
  );
}
