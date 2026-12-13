import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { Report, reportPreview } from '../domain/Report';
import { CheckKind, CheckState, CheckMetrics, PositionStats } from 'foundation';
import { ReportRepository } from '../domain/ReportRepository';
import { ReportsViewModel } from './ReportsViewModel';
import { delta } from '../domain/Metrics';

@ComponentV2
export struct ReportsPanel {
  @Param repository: ReportRepository | undefined = undefined;
  @Param selectedId: number = 0;
  @Event onRecheck: (kind: CheckKind, id: number) => void = () => {};
  @Local vm: ReportsViewModel = new ReportsViewModel();

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  aboutToAppear(): void {
    if (!this.repository) {
      this.vm.error = this.label($r('app.string.reports_load_error'));
      return;
    }
    this.vm.attach(this.repository, (resource: Resource) => this.label(resource));
    this.vm.load(false);
    if (this.selectedId > 0) {
      this.vm.select(this.selectedId);
    }
  }

  private confirmDelete(id: number): void {
    this.getUIContext().showAlertDialog({
      title: id === 0 ? this.label($r('app.string.reports_clear_question')) : this.label($r('app.string.reports_delete_question')),
      message: this.label($r('app.string.reports_irreversible')),
      primaryButton: { value: this.label($r('app.string.reports_cancel')), action: () => {} },
      secondaryButton: { value: this.label($r('app.string.reports_delete')), action: () => {
        this.vm.remove(id);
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
        }).catch(() => { this.vm.error = this.label($r('app.string.reports_incomplete')); });
      } }
    });
  }

  private state(value: CheckState): string {
    switch (value) {
      case CheckState.NotRun:
        return this.label($r('app.string.reports_metric_notrun'));
      case CheckState.Passed:
        return this.label($r('app.string.reports_metric_passed'));
      case CheckState.Denied:
        return this.label($r('app.string.reports_metric_denied'));
      case CheckState.Disabled:
        return this.label($r('app.string.reports_metric_disabled'));
      case CheckState.Unknown:
        return this.label($r('app.string.reports_metric_unknown'));
      case CheckState.Failed:
        return this.label($r('app.string.reports_metric_failed'));
      case CheckState.Empty:
        return this.label($r('app.string.reports_metric_empty'));
      case CheckState.Timeout:
        return this.label($r('app.string.reports_metric_timeout'));
      case CheckState.Cancelled:
        return this.label($r('app.string.reports_metric_cancelled'));
      case CheckState.Insufficient:
        return this.label($r('app.string.reports_metric_insufficient'));
      case CheckState.Unresolved:
        return this.label($r('app.string.reports_metric_unresolved'));
      default:
        return '';
    }
  }

  private comparison(now: CheckMetrics, prior?: CheckMetrics): string {
    const lines: string[] = [];
    if (now.steps.permission !== CheckState.NotRun || (prior && prior.steps.permission !== CheckState.NotRun)) {
      lines.push(this.label($r('app.string.reports_metric_permission')) + ' · ' +
        (prior ? this.state(prior.steps.permission) + ' → ' : '') + this.state(now.steps.permission));
    }
    if (now.steps.adapter !== CheckState.NotRun || (prior && prior.steps.adapter !== CheckState.NotRun)) {
      lines.push(this.label($r('app.string.reports_metric_adapter')) + ' · ' +
        (prior ? this.state(prior.steps.adapter) + ' → ' : '') + this.state(now.steps.adapter));
    }
    if (now.steps.discovery !== CheckState.NotRun || (prior && prior.steps.discovery !== CheckState.NotRun)) {
      lines.push(this.label($r('app.string.reports_metric_discovery')) + ' · ' +
        (prior ? this.state(prior.steps.discovery) + ' → ' : '') + this.state(now.steps.discovery));
    }
    if (now.steps.resolution !== CheckState.NotRun || (prior && prior.steps.resolution !== CheckState.NotRun)) {
      lines.push(this.label($r('app.string.reports_metric_resolution')) + ' · ' +
        (prior ? this.state(prior.steps.resolution) + ' → ' : '') + this.state(now.steps.resolution));
    }
    if (now.count !== undefined) {
      lines.push(this.label($r('app.string.reports_metric_count')) + ' · ' + delta(prior?.count, now.count));
    }
    if (now.pending !== undefined) {
      lines.push(this.label($r('app.string.reports_metric_pending')) + ' · ' + delta(prior?.pending, now.pending));
    }
    if (now.failed !== undefined) {
      lines.push(this.label($r('app.string.reports_metric_failed_count')) + ' · ' + delta(prior?.failed, now.failed));
    }
    this.signalLines(lines, 'A', now.positionA, prior?.positionA);
    this.signalLines(lines, 'B', now.positionB, prior?.positionB);
    return lines.join('\n');
  }

  private signalLines(lines: string[], place: string, now?: PositionStats, prior?: PositionStats): void {
    if (now) {
      lines.push(place + ' · ' + this.label($r('app.string.reports_metric_samples')) + ' ' +
        delta(prior?.count, now.count));
      if (now.count > 0) {
        lines.push(place + ' · ' + this.label($r('app.string.reports_metric_median')) + ' ' +
          delta(prior?.count ? prior.median : undefined, now.median));
      }
    }
  }

  @Builder
  report(item: Report) {
    Column({ space: 14 }) {
      if (this.vm.previous) {
        Text(this.label($r('app.string.reports_prior')) + new Date(this.vm.previous.createdAt).toLocaleString()).fontSize(14)
        Text(this.vm.previous.summary)
        Divider()
      }
      Text(this.label($r('app.string.reports_current')) + new Date(item.createdAt).toLocaleString()).fontSize(14)
      Text(item.summary).fontSize(18)
      if (item.metrics) {
        Text(this.comparison(item.metrics, this.vm.previous?.metrics)).fontSize(16)
      }
      if (item.note) {
        Text(item.note)
      }
      Button(this.label($r('app.string.reports_repeat'))).onClick(() => this.onRecheck(item.kind, item.id))
      Button(this.label($r('app.string.reports_preview'))).onClick(() => this.preview(item))
      Button(this.label($r('app.string.reports_delete_one'))).onClick(() => this.confirmDelete(item.id))
      Button(this.label($r('app.string.reports_show_all'))).onClick(() => { this.vm.close(); })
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
      if (this.vm.error) {
        Text(this.vm.error)
        Button(this.label($r('app.string.reports_refresh'))).onClick(() => this.vm.load(false))
      }
      if (this.vm.detail) {
        this.report(this.vm.detail)
      } else {
        if (this.vm.rows.length === 0 && !this.vm.error) {
          Text(this.label($r('app.string.reports_empty')))
        }
        ForEach(this.vm.rows, (row: Report) => {
          Column({ space: 8 }) {
            Text(new Date(row.createdAt).toLocaleString()).fontSize(14).fontColor('#596577')
            Text(row.summary).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16).backgroundColor('#F1F5FB')
          .borderRadius(14).onClick(() => this.vm.select(row.id))
        }, (row: Report) => row.id.toString())
        if (this.vm.more) {
          Button(this.label($r('app.string.reports_more'))).onClick(() => this.vm.load(true))
        }
        if (this.vm.rows.length > 0) {
          Button(this.label($r('app.string.reports_clear'))).onClick(() => this.confirmDelete(0))
        }
      }
    }.width('100%')
  }
}
