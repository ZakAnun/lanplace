import { InventoryViewModel } from 'nearby';
import { common } from '@kit.AbilityKit';
import { DiagnosticsPanel } from 'diagnostics';
import { ReportsPanel, saveReport } from 'reports';
import { AppleTheme, CheckKind, ReportDraft } from 'foundation';
import { DeviceCheckSource } from '../entryability/DeviceCheckSource';

export enum ToolView {
  Menu,
  Reports,
  Bluetooth,
  Printer,
  Signal
}

export interface ToolRoute {
  kind: ToolView;
  sourceId?: number;
  selectedId?: number;
}

@Component
export struct DeviceTools {
  model: InventoryViewModel = new InventoryViewModel();
  paths: NavPathStack = new NavPathStack();
  route: ToolRoute = { kind: ToolView.Menu };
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

  private open(kind: ToolView, sourceId?: number): void {
    const target: ToolRoute = { kind: kind, sourceId: sourceId };
    this.paths.pushPathByName('tools', target);
  }

  private checkKind(kind: ToolView): CheckKind {
    if (kind === ToolView.Printer) {
      return CheckKind.Printer;
    }
    return kind === ToolView.Signal ? CheckKind.Signal : CheckKind.Bluetooth;
  }

  private toolView(kind: CheckKind): ToolView {
    if (kind === CheckKind.Printer) {
      return ToolView.Printer;
    }
    return kind === CheckKind.Signal ? ToolView.Signal : ToolView.Bluetooth;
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
        const target: ToolRoute = { kind: ToolView.Reports, selectedId: id };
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
  choice(kind: ToolView, title: string, detail: string) {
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
        if (this.route.kind === ToolView.Menu) {
          this.choice(ToolView.Bluetooth, this.label($r('app.string.tools_ble')),
            this.label($r('app.string.tools_ble_detail')))
          this.choice(ToolView.Printer, this.label($r('app.string.tools_ipp')),
            this.label($r('app.string.tools_ipp_detail')))
          this.choice(ToolView.Signal, this.label($r('app.string.tools_signal_link')),
            this.label($r('app.string.tools_signal_detail')))
          this.choice(ToolView.Reports, this.label($r('app.string.tools_reports')),
            this.label($r('app.string.tools_history_detail')))
        } else if (this.route.kind === ToolView.Reports) {
          ReportsPanel({
            selectedId: this.route.selectedId ?? 0,
            onRecheck: (kind: CheckKind, id: number) => this.open(this.toolView(kind), id)
          })
        } else {
          DiagnosticsPanel({
            kind: this.checkKind(this.route.kind),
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
