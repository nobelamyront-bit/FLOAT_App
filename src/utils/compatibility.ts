import type { Profile, WalletState } from '../types';
import { haversineKm } from './format';

/**
 * Determines whether a viewer is interested in a candidate's gender based on
 * the viewer's gender & sexuality.
 */
function isAttractedTo(viewer: Profile, candidate: Profile): boolean {
  const s = viewer.sexuality;
  const vg = viewer.gender;
  const cg = candidate.gender;

  if (s === 'Bisexual' || s === 'Queer') return true;
  if (s === 'Straight') {
    if (vg === 'Woman') return cg === 'Man';
    if (vg === 'Man') return cg === 'Woman';
    return true;
  }
  if (s === 'Gay') {
    if (vg === 'Man') return cg === 'Man';
    if (vg === 'Woman') return cg === 'Woman';
    return true;
  }
  if (s === 'Lesbian') {
    return cg === 'Woman';
  }
  return true;
}

/**
 * Returns true when both profiles' gender/sexuality preferences align mutually.
 */
export function isMutuallyCompatibleOrientation(a: Profile, b: Profile): boolean {
  return isAttractedTo(a, b) && isAttractedTo(b, a);
}

/**
 * Proximity bonus (0-8 points) based on distance in km between two profiles.
 */
export function calculateProximityScore(a?: Profile, b?: Profile): number {
  if (
    !a ||
    !b ||
    typeof a.lat !== 'number' ||
    typeof a.lng !== 'number' ||
    typeof b.lat !== 'number' ||
    typeof b.lng !== 'number'
  ) {
    return 0;
  }
  const km = haversineKm(a.lat, a.lng, b.lat, b.lng);
  if (km <= 3) return 8;
  if (km <= 6) return 5;
  if (km <= 12) return 2;
  return 0;
}

export function isPopShieldActiveForWallet(wallet?: WalletState | null, nowMs = Date.now()): boolean {
  if (!wallet?.popShieldExpiresAt) return false;
  return new Date(wallet.popShieldExpiresAt).getTime() > nowMs;
}
