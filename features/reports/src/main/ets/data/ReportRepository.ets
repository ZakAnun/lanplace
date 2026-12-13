import { common } from '@kit.AbilityKit';
import { ReportDraft } from 'foundation';
import { Report } from '../domain/Report';
import { ReportRepository as ReportRepositoryPort } from '../domain/ReportRepository';
import { reportsPage, lookup, deleteReport, clearReports, saveReport as insert } from './ReportStore';

export class ReportRepository implements ReportRepositoryPort {
  private context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  page(offset: number): Promise<Report[]> {
    return reportsPage(this.context, offset);
  }

  find(id: number): Promise<Report | undefined> {
    return lookup(this.context, id);
  }

  remove(id: number): Promise<void> {
    return id === 0 ? clearReports(this.context) : deleteReport(this.context, id);
  }

  save(draft: ReportDraft): Promise<number> {
    return insert(this.context, draft);
  }
}

export function createReportRepository(context: common.UIAbilityContext): ReportRepositoryPort {
  return new ReportRepository(context);
}
