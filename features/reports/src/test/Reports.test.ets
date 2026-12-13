import { describe, it, expect } from '@ohos/hypium';
import { reportPreview } from '../main/ets/domain/Report';
import { validateReportVersion } from '../main/ets/data/ReportStore';
import { encodeMetrics, decodeMetrics, delta } from '../main/ets/domain/Metrics';
import { ReportDraft, CheckKind, CheckMetrics, CheckState } from 'foundation';

export default function reportsTest() {
  describe('Reports', () => {
    it('sharesOnlyReviewedSummary', 0, () => {
      const draft: ReportDraft = {
        kind: CheckKind.Signal, createdAt: 1234, summary: 'A -45 / B -60', note: 'private', sourceId: 987
      };
      expect(reportPreview(draft)).assertEqual('A -45 / B -60');
    });
    it('validatesAggregatesAndFallsBackForDamagedOrLegacyRows', 0, () => {
      const metrics: CheckMetrics = {
        schemaVersion: 1,
        steps: { permission: CheckState.Passed, adapter: CheckState.Disabled,
          discovery: CheckState.NotRun, resolution: CheckState.NotRun }, count: 0
      };
      const raw = encodeMetrics(metrics);
      expect(decodeMetrics(raw)?.count).assertEqual(0);
      expect(decodeMetrics(raw.replace('disabled', 'private')) === undefined).assertTrue();
      expect(decodeMetrics('{') === undefined).assertTrue();
      expect(decodeMetrics(null) === undefined).assertTrue();
      metrics.count = -1;
      let rejected = false;
      try {
        encodeMetrics(metrics);
      } catch (_) {
        rejected = true;
      }
      expect(rejected).assertTrue();
    });
    it('stampsCurrentMetricSchemaAndUpgradesLegacyPayloadInMemory', 0, () => {
      const metrics: CheckMetrics = {
        schemaVersion: 1,
        steps: { permission: CheckState.Passed, adapter: CheckState.Passed,
          discovery: CheckState.Empty, resolution: CheckState.NotRun }, count: 0
      };
      expect(decodeMetrics(encodeMetrics(metrics))?.schemaVersion).assertEqual(1);
      const legacy = '{"steps":{"permission":"passed","adapter":"passed",' +
        '"discovery":"empty","resolution":"notRun"},"count":0}';
      expect(decodeMetrics(legacy)?.schemaVersion).assertEqual(1);
    });
    it('showsSignedChangesWithoutInventingLegacyValues', 0, () => {
      expect(delta(0, 3)).assertEqual('0 → 3 (+3)');
      expect(delta(-50, -60)).assertEqual('-50 → -60 (-10)');
      expect(delta(undefined, 0)).assertEqual('0');
    });
    it('rejectsFutureSchemaBeforeMigration', 0, () => {
      validateReportVersion(0);
      validateReportVersion(1);
      validateReportVersion(2);
      let rejected = false;
      try {
        validateReportVersion(3);
      } catch (_) {
        rejected = true;
      }
      expect(rejected).assertTrue();
    });
  });
}
