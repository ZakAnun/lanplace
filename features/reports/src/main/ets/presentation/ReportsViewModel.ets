import { Report } from '../domain/Report';
import { ReportRepository } from '../domain/ReportRepository';

@ObservedV2
export class ReportsViewModel {
  @Trace rows: Report[] = [];
  @Trace detail: Report | undefined = undefined;
  @Trace previous: Report | undefined = undefined;
  @Trace error: string = '';
  @Trace more: boolean = false;
  private revision: number = 0;

  private repository?: ReportRepository;
  private label: (resource: Resource) => string = () => '';
  private pageRevision: number = 0;

  attach(repository: ReportRepository, label: (resource: Resource) => string): void {
    this.repository = repository;
    this.label = label;
  }

  close(): void {
    this.revision++;
    this.detail = undefined;
    this.previous = undefined;
  }

  async remove(id: number): Promise<void> {
    if (!this.repository) {
      return;
    }
    try {
      await this.repository.remove(id);
      this.close();
      this.rows = [];
      await this.load(false);
    } catch (_) {
      this.error = this.label($r('app.string.reports_delete_error'));
    }
  }

  async load(append: boolean): Promise<void> {
    if (!this.repository) {
      return;
    }
    const pageToken = ++this.pageRevision;
    try {
      const offset = append ? this.rows.length : 0;
      const page = await this.repository.page(offset);
      if (pageToken !== this.pageRevision) {
        return;
      }
      this.rows = append ? this.rows.slice(0, offset).concat(page) : page;
      this.more = page.length === 20;
      this.error = '';
    } catch (_) {
      if (pageToken !== this.pageRevision) {
        return;
      }
      this.error = this.label($r('app.string.reports_load_error'));
    }
  }

  async select(id: number): Promise<void> {
    const token = ++this.revision;
    if (!this.repository) {
      return;
    }
    try {
      const current = await this.repository.find(id);
      const prior = current?.sourceId ? await this.repository.find(current.sourceId) : undefined;
      if (token === this.revision) {
        this.detail = current;
        this.previous = prior;
      }
    } catch (_) {
      if (token !== this.revision) {
        return;
      }
      this.error = this.label($r('app.string.reports_read_error'));
    }
  }

}
