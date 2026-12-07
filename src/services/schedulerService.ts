import type { SimState } from '../types';
import { DataService } from './dataService';
import { MatchingService } from './matchingService';

export const SchedulerService = {
  advanceTo8PM(activeUserId?: string): SimState {
    const current = DataService.getSimState();
    const updated = DataService.updateSimState({ isReckoningTime: true, isEarlyBirdHour: false });
    if (activeUserId) {
      MatchingService.runReckoningForUser(activeUserId, current.dayNumber);
    }
    return updated;
  },

  advanceTo6PMEarlyBird(activeUserId?: string): SimState {
    const current = DataService.getSimState();
    const updated = DataService.updateSimState({ isReckoningTime: true, isEarlyBirdHour: true });
    if (activeUserId) {
      MatchingService.runReckoningForUser(activeUserId, current.dayNumber);
    }
    return updated;
  },

  advanceNewDay(): SimState {
    const current = DataService.getSimState();
    return DataService.updateSimState({
      dayNumber: current.dayNumber + 1,
      isReckoningTime: false,
      isEarlyBirdHour: false,
    });
  },
};
