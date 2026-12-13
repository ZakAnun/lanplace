import { InventoryViewModel } from 'nearby';
import { common } from '@kit.AbilityKit';
import { DiagnosticsPanel } from 'diagnostics';
import { ReportsPanel, saveReport } from 'reports';
import { AppleTheme, ReportDraft } from 'foundation';
import { DeviceCheckSource } from '../entryability/DeviceCheckSource';

export interface ToolRoute {
  kind: string;
  sourceId?: number;
  selectedId?: number;
}

@Component
export struct DeviceTools {
  model: InventoryViewModel = new InventoryViewModel();
  paths: NavPathStack = new NavPathStack();
  route: ToolRoute = { kind: 'menu' };
  @Prop active: boolean = true;
  private source: DeviceCheckSource | undefined = undefined;
  private saving: boolean = false;

  aboutToDisappear(): void {
    this.model.clearPrinter();
    this.source?.stop();
    this.source = undefined;
  }

  aboutToAppear(): void {
    this.source = new DeviceCheckSource(this.context());
  }

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private open(kind: string, sourceId?: number): void {
    const target: ToolRoute = { kind: kind, sourceId: sourceId };
    this.paths.pushPathByName('tools', target);
  }

  private async save(draft: ReportDraft): Promise<void> {
    if (this.saving || !this.active) {
      return;
    }
    this.saving = true;
    try {
      draft.sourceId = this.route.sourceId;
      const id = await saveReport(this.context(), draft);
      if (this.active && this.source) {
        const target: ToolRoute = { kind: 'reports', selectedId: id };
        this.paths.popToIndex(0, false);
        this.paths.pushPathByName('tools', target);
      }
    } catch (_) {
      this.getUIContext().getPromptAction().showToast({ message: this.label($r('app.string.tools_save_error')) });
    } finally {
      this.saving = false;
    }
  }

  @Builder
  choice(kind: string, title: string, detail: string) {
    Column({ space: 6 }) {
      Text(title).fontSize(19).fontWeight(FontWeight.Medium).fontColor(AppleTheme.PRIMARY)
      Text(detail).fontSize(15).fontColor('#445467')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(18)
    .backgroundColor('#F1F5FB')
    .borderRadius(16)
    .onClick(() => this.open(kind))
  }

  private label(resource: Resource): string {
    try {
      return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? '';
    } catch (_) {
      return '';
    }
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        if (this.route.kind === 'menu') {
          this.choice('ble', this.label($r('app.string.tools_ble')), this.label($r('app.string.tools_ble_detail')))
          this.choice('ipp', this.label($r('app.string.tools_ipp')), this.label($r('app.string.tools_ipp_detail')))
          this.choice('signal', this.label($r('app.string.tools_signal_link')), this.label($r('app.string.tools_signal_detail')))
          this.choice('reports', this.label($r('app.string.tools_reports')), this.label($r('app.string.tools_history_detail')))
        } else if (this.route.kind === 'reports') {
          ReportsPanel({
            selectedId: this.route.selectedId ?? 0,
            onRecheck: (kind: string, id: number) => this.open(kind, id)
          })
        } else {
          DiagnosticsPanel({
            kind: this.route.kind,
            english: this.context().config.language?.startsWith('en') ?? false,
            active: this.active,
            source: this.source,
            onPrinter: (key: string) => {
              const device = this.source?.printer(key);
              if (device) {
                this.model.selectPrinter(device);
                this.paths.pushPathByName('workbench', key);
              }
            },
            onSave: (draft: ReportDraft) => { this.save(draft); }
          })
        }
      }.width('100%').padding(20)
    }.height('100%').width('100%').align(Alignment.Top)
  }
}
