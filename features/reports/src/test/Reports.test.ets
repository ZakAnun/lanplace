import { describe, it, expect } from '@ohos/hypium';
import { reportPreview } from '../main/ets/Report';
import { validateReportVersion } from '../main/ets/ReportStore';
import { ReportDraft } from 'foundation';

export default function reportsTest() {
  describe('Reports', () => {
    it('sharesOnlyReviewedSummary', 0, () => {
      const draft: ReportDraft = {
        kind: 'signal', createdAt: 1234, summary: 'A -45 / B -60', note: 'private', sourceId: 987
      };
      expect(reportPreview(draft)).assertEqual('A -45 / B -60');
    });
    it('rejectsFutureSchemaBeforeMigration', 0, () => {
      validateReportVersion(0);
      validateReportVersion(1);
      let rejected = false;
      try {
        validateReportVersion(2);
      } catch (_) {
        rejected = true;
      }
      expect(rejected).assertTrue();
    });
  });
}
