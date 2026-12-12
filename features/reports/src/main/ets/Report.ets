import { ReportDraft } from 'foundation';

export interface Report extends ReportDraft {
  id: number;
}

export function reportPreview(draft: ReportDraft): string {
  return draft.summary;
}
