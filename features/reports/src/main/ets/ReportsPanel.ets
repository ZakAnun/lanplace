import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { Report, reportPreview } from './Report';
import { reportsPage, lookup, deleteReport, clearReports } from './ReportStore';

@ComponentV2
export struct ReportsPanel {
  @Param selectedId: number = 0;
  @Event onRecheck: (kind: string, id: number) => void = () => {};
  @Local rows: Report[] = [];
  @Local detail: Report | undefined = undefined;
  @Local previous: Report | undefined = undefined;
  @Local error: string = '';
  @Local more: boolean = false;
  private revision: number = 0;

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  aboutToAppear(): void {
    this.load(false);
    if (this.selectedId > 0) {
      this.select(this.selectedId);
    }
  }

  private async load(append: boolean): Promise<void> {
    try {
      const offset = append ? this.rows.length : 0;
      const page = await reportsPage(this.context(), offset);
      this.rows = append ? this.rows.slice(0, offset).concat(page) : page;
      this.more = page.length === 20;
      this.error = '';
    } catch (_) {
      this.error = this.label($r('app.string.reports_load_error'));
    }
  }

  private async select(id: number): Promise<void> {
    const token = ++this.revision;
    try {
      const current = await lookup(this.context(), id);
      const prior = current?.sourceId ? await lookup(this.context(), current.sourceId) : undefined;
      if (token === this.revision) {
        this.detail = current;
        this.previous = prior;
      }
    } catch (_) {
      this.error = this.label($r('app.string.reports_read_error'));
    }
  }

  private confirmDelete(id: number): void {
    this.getUIContext().showAlertDialog({
      title: id === 0 ? this.label($r('app.string.reports_clear_question')) : this.label($r('app.string.reports_delete_question')),
      message: this.label($r('app.string.reports_irreversible')),
      primaryButton: { value: this.label($r('app.string.reports_cancel')), action: () => {} },
      secondaryButton: { value: this.label($r('app.string.reports_delete')), action: () => {
        const task = id === 0 ? clearReports(this.context()) : deleteReport(this.context(), id);
        task.then(() => {
          this.revision++;
          this.detail = undefined;
          this.previous = undefined;
          this.load(false);
        }).catch(() => { this.error = this.label($r('app.string.reports_delete_error')); });
      } }
    });
  }

  private preview(item: Report): void {
    const text = reportPreview(item);
    this.getUIContext().showAlertDialog({
      title: this.label($r('app.string.reports_preview')),
      message: text,
      primaryButton: { value: this.label($r('app.string.reports_cancel')), action: () => {} },
      secondaryButton: { value: this.label($r('app.string.reports_share')), action: () => {
        const record: systemShare.SharedRecord = { utd: 'general.plain-text', content: text, title: this.label($r('app.string.reports_brand')) };
        const controller = new systemShare.ShareController(new systemShare.SharedData(record));
        controller.show(this.context(), {
          selectionMode: systemShare.SelectionMode.SINGLE, previewMode: systemShare.SharePreviewMode.DEFAULT
        }).catch(() => { this.error = this.label($r('app.string.reports_incomplete')); });
      } }
    });
  }

  @Builder
  report(item: Report) {
    Column({ space: 14 }) {
      if (this.previous) {
        Text(this.label($r('app.string.reports_prior')) + new Date(this.previous.createdAt).toLocaleString()).fontSize(14)
        Text(this.previous.summary)
        Divider()
      }
      Text(this.label($r('app.string.reports_current')) + new Date(item.createdAt).toLocaleString()).fontSize(14)
      Text(item.summary).fontSize(18)
      if (item.note) {
        Text(item.note)
      }
      Button(this.label($r('app.string.reports_repeat'))).onClick(() => this.onRecheck(item.kind, item.id))
      Button(this.label($r('app.string.reports_preview'))).onClick(() => this.preview(item))
      Button(this.label($r('app.string.reports_delete_one'))).onClick(() => this.confirmDelete(item.id))
      Button(this.label($r('app.string.reports_show_all'))).onClick(() => { this.detail = undefined; })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private label(resource: Resource): string {
    try {
      return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? '';
    } catch (_) {
      return '';
    }
  }

  build() {
    Column({ space: 16 }) {
      if (this.error) {
        Text(this.error)
        Button(this.label($r('app.string.reports_refresh'))).onClick(() => this.load(false))
      }
      if (this.detail) {
        this.report(this.detail)
      } else {
        if (this.rows.length === 0 && !this.error) {
          Text(this.label($r('app.string.reports_empty')))
        }
        ForEach(this.rows, (row: Report) => {
          Column({ space: 8 }) {
            Text(new Date(row.createdAt).toLocaleString()).fontSize(14).fontColor('#596577')
            Text(row.summary).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16).backgroundColor('#F1F5FB')
          .borderRadius(14).onClick(() => this.select(row.id))
        }, (row: Report) => row.id.toString())
        if (this.more) {
          Button(this.label($r('app.string.reports_more'))).onClick(() => this.load(true))
        }
        if (this.rows.length > 0) {
          Button(this.label($r('app.string.reports_clear'))).onClick(() => this.confirmDelete(0))
        }
      }
    }.width('100%')
  }
}
