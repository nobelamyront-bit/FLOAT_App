import { AUTH_STORAGE_KEY } from '../constants/options';
import type { Profile } from '../types';
import { DataService } from './dataService';

export const AuthService = {
  getCurrentUserId(): string | null {
    try {
      return typeof localStorage !== 'undefined' ? localStorage.getItem(AUTH_STORAGE_KEY) : null;
    } catch {
      return null;
    }
  },

  getCurrentUser(): Profile | null {
    const id = this.getCurrentUserId();
    if (!id) return null;
    return DataService.getProfileById(id);
  },

  signInAs(userId: string): Profile | null {
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.setItem(AUTH_STORAGE_KEY, userId);
      }
    } catch (e) {
      console.error('Auth persist error:', e);
    }
    return DataService.getProfileById(userId);
  },

  signOut(): void {
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.removeItem(AUTH_STORAGE_KEY);
      }
    } catch (e) {
      console.error('Auth signOut error:', e);
    }
  },

  createNewAccountSession(name: string): Profile {
    return {
      id: `usr_custom_${Date.now()}`,
      display_name: name,
      age: 27,
      gender: 'Woman',
      sexuality: 'Straight',
      city: 'Brooklyn, NY',
      lat: 40.6782,
      lng: -73.9442,
      bio: '',
      icebreaker_1: '',
      icebreaker_2: '',
      icebreaker_3: '',
      avatar_url:
        'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80',
      popped_count: 0,
      is_ghost: false,
    };
  },
};
