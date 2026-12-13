import { describe, it, expect } from '@ohos/hypium';
import { compareSignal, signalStats } from '../main/ets/domain/Signal';

export default function diagnosticsTest(): void {
  describe('Diagnostics', () => {
    it('filtersInvalidAndUsesMedian', 0, () => {
      const stats = signalStats([-65, -70, 127, -90, -60, 0, -64, -63]);
      expect(stats.count).assertEqual(6);
      expect(stats.median).assertEqual(-64.5);
      expect(stats.low).assertEqual(-90);
      expect(stats.high).assertEqual(-60);
    });
    it('fourSamplesAreInsufficientAndFiveCanPreferA', 0, () => {
      const a = signalStats([-60, -61, -59, -63, -57]);
      expect(compareSignal(a, signalStats([-70, -71, -75, -80]), true).includes('Fewer')).assertTrue();
      expect(compareSignal(a, signalStats([-70, -71, -75, -80, -78]), true).includes('A was stronger')).assertTrue();
    });
    it('requiresFiveAndDisjointQuartiles', 0, () => {
      const a = signalStats([-80, -79, -78, -77, -75]);
      expect(compareSignal(a, signalStats([])).includes('不足')).assertTrue();
      expect(compareSignal(a, signalStats([-78, -77, -69, -65, -64])).includes('重叠')).assertTrue();
      expect(compareSignal(a, signalStats([-75, -66, -64, -63, -60])).includes('B 强 14 dB')).assertTrue();
    });
  });
}
