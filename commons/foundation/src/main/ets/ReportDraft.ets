/** User-approved summary only. No device identifiers or raw packets. */
export interface ReportDraft {
  kind: string;
  createdAt: number;
  summary: string;
  note?: string;
  sourceId?: number;
}
