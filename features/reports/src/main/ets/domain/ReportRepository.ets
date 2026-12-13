import { ReportDraft } from 'foundation';
import { Report } from './Report';

export interface ReportRepository {
  page(offset: number): Promise<Report[]>;
  find(id: number): Promise<Report | undefined>;
  remove(id: number): Promise<void>;
  save(draft: ReportDraft): Promise<number>;
}
