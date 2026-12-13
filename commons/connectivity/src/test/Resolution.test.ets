import { describe, it, expect } from '@ohos/hypium';
import { ResolutionTracker } from '../main/ets/ResolutionTracker';

export default function resolutionTest(): void {
  describe('ResolutionTracker', () => {
    it('distinguishesEmptyPendingFailedAndResolved', 0, () => {
      const tracker = new ResolutionTracker();
      expect(tracker.pending).assertEqual(0);
      const first = tracker.begin('printer');
      expect(tracker.pending).assertEqual(1);
      tracker.finish('printer', first, false);
      expect(tracker.failed).assertEqual(1);
      const retry = tracker.begin('printer');
      expect(tracker.finish('printer', first, true)).assertFalse();
      expect(tracker.finish('printer', retry, true)).assertTrue();
      expect(tracker.failed).assertEqual(0);
      expect(tracker.pending).assertEqual(0);
    });
    it('lostServiceDiscardsLateResolution', 0, () => {
      const tracker = new ResolutionTracker();
      const token = tracker.begin('p');
      tracker.lost('p');
      expect(tracker.finish('p', token, true)).assertFalse();
    });
  });
}
