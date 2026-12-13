import { CheckResult } from '../domain/RunCheck';
import { CheckSource, DiagnosticRepository, PrinterResult } from '../domain/DiagnosticRepository';
import { CheckKind, CheckState, ReportDraft } from 'foundation';
import { ScannedDevice } from 'connectivity';
import { compareSignal, describeSignal } from '../domain/Signal';
import { DiagnosticsViewModel } from './DiagnosticsViewModel';

@ComponentV2
export struct DiagnosticsPanel {
  @Param english: boolean = false;
  @Param kind: CheckKind = CheckKind.Bluetooth;
  @Param active: boolean = true;
  @Param source: CheckSource | undefined = undefined;
  @Param repository: DiagnosticRepository | undefined = undefined;
  @Event onPrinter: (key: string) => void = () => {};
  @Local opening: boolean = false;
  private refreshAfterSettings: boolean = false;
  private alive: boolean = true;
  @Event onSave: (draft: ReportDraft) => void = () => {};
  @Local vm: DiagnosticsViewModel = new DiagnosticsViewModel();
  @Local note: string = '';

  @Monitor('active')
  private visibilityChanged(): void {
    if (!this.active) {
      this.vm.cancel();
    } else if (this.refreshAfterSettings) {
      this.refreshAfterSettings = false;
      this.run();
    }
  }

  private async settings(): Promise<void> {
    if (!this.source?.settings || this.opening || this.vm.running) {
      return;
    }
    this.opening = true;
    try {
      const granted = await this.source.settings();
      if (granted && this.alive) {
        if (this.active) {
          this.run();
        } else {
          this.refreshAfterSettings = true;
        }
      }
    } catch (_) {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.diagnostics_unknown') });
    } finally {
      this.opening = false;
    }
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.vm.cancel();
  }

  private run(): void {
    if (this.active && this.repository) {
      this.vm.run(this.kind, this.repository);
    }
  }

  private save(): void {
    const draft = this.vm.draft(this.summary(), this.note);
    if (draft) {
      this.onSave(draft);
    }
  }

  private status(): string {
    if (this.vm.preparing) {
      return this.label($r('app.string.diagnostics_prepare'));
    }
    if (this.vm.running) {
      return this.vm.target ? this.label($r('app.string.diagnostics_measuring')) :
        this.label($r('app.string.diagnostics_waiting'));
    }
    if (this.vm.state === CheckState.Cancelled) {
      return this.label($r('app.string.diagnostics_interrupted'));
    }
    if (this.vm.first && !this.vm.result) {
      return describeSignal('A', this.vm.first, this.english) + this.label($r('app.string.diagnostics_move_b'));
    }
    return this.vm.target && !this.vm.result ? this.label($r('app.string.diagnostics_selected')) +
      this.vm.name + this.label($r('app.string.diagnostics_move_a')) : '';
  }

  private summary(result: CheckResult | undefined = this.vm.result): string {
    if (!result) {
      return '';
    }
    if (result.metrics.steps.resolution === CheckState.Timeout ||
      result.metrics.steps.resolution === CheckState.Unresolved) {
      return this.label($r('app.string.diagnostics_ipp_partial')) + (result.metrics.count ?? 0) +
        this.label($r('app.string.diagnostics_ipp_failed')) + (result.metrics.failed ?? 0) +
        this.label($r('app.string.diagnostics_ipp_pending')) + (result.metrics.pending ?? 0);
    }
    switch (result.state) {
      case CheckState.Denied:
        return this.label($r('app.string.diagnostics_denied'));
      case CheckState.Disabled:
        return result.kind === CheckKind.Printer ? this.label($r('app.string.diagnostics_wifi_off')) :
          this.label($r('app.string.diagnostics_disabled'));
      case CheckState.Unknown:
        return this.label($r('app.string.diagnostics_unknown'));
      case CheckState.Timeout:
        return this.label($r('app.string.diagnostics_timeout'));
      case CheckState.Failed:
        return this.label($r('app.string.diagnostics_failed'));
    }
    const a = result.metrics.positionA;
    const b = result.metrics.positionB;
    if (a) {
      return describeSignal('A', a, this.english) + (b ? '\n' + describeSignal('B', b, this.english) +
        '\n' + compareSignal(a, b, this.english) : this.label($r('app.string.diagnostics_insufficient')));
    }
    const count = result.metrics.count ?? 0;
    if (result.kind === CheckKind.Printer) {
      return this.label($r('app.string.diagnostics_wifi')) + (count > 0 ?
        this.label($r('app.string.diagnostics_resolved')) + count + this.label($r('app.string.diagnostics_addresses')) :
        this.label($r('app.string.diagnostics_no_ipp')));
    }
    return this.label($r('app.string.diagnostics_enabled')) + (count > 0 ?
      this.label($r('app.string.diagnostics_found')) + count + this.label($r('app.string.diagnostics_broadcasts')) :
      this.label($r('app.string.diagnostics_none')));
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
      Text(this.kind === CheckKind.Signal ? this.label($r('app.string.diagnostics_signal_hint')) :
        this.kind === CheckKind.Printer ? this.label($r('app.string.diagnostics_ipp_hint')) :
          this.label($r('app.string.diagnostics_ble_hint')))
      if (this.status()) {
        Text(this.status())
      }
      if (this.vm.result && (this.vm.running || this.vm.state === CheckState.Cancelled)) {
        Text(this.label($r('app.string.diagnostics_previous')))
      }
      if (this.vm.running) {
        if (this.vm.result) {
          Text(this.summary())
        }
        Button(this.label($r('app.string.diagnostics_stop'))).onClick(() => this.vm.cancel())
      } else {
        Button(this.kind !== CheckKind.Signal ? this.label($r('app.string.diagnostics_start')) :
          !this.vm.target ? this.label($r('app.string.diagnostics_search')) :
            this.vm.first ? this.label($r('app.string.diagnostics_b')) : this.label($r('app.string.diagnostics_a')))
          .onClick(() => this.run())
        if (this.kind === CheckKind.Signal && this.vm.target) {
          Button(this.label($r('app.string.diagnostics_reset'))).onClick(() => {
            this.vm.select('', '');
            this.note = '';
          })
        }
        if (this.vm.result) {
          if (this.vm.previous && this.vm.state !== CheckState.Cancelled) {
            Text(this.label($r('app.string.diagnostics_previous')) + ' · ' + this.summary(this.vm.previous))
              .fontSize(14).width('100%')
          }
          Text(this.summary()).fontSize(18).width('100%')
          if (this.vm.result.state === CheckState.Denied) {
            Button($r('app.string.diagnostics_settings')).enabled(!this.opening).onClick(() => this.settings())
          }
          if (this.kind === CheckKind.Printer) {
            ForEach(this.vm.printers, (row: PrinterResult) => {
              Button(row.name + ' · ' + new Date(row.seenAt).toLocaleTimeString() + ' ›')
                .onClick(() => this.onPrinter(row.key))
            }, (row: PrinterResult) => row.key)
          }
          if (this.kind !== CheckKind.Signal || this.vm.target) {
            TextInput({ placeholder: this.label($r('app.string.diagnostics_note')), text: this.note })
              .maxLength(120).onChange((value: string) => { this.note = value; })
            Button(this.label($r('app.string.diagnostics_save'))).onClick(() => this.save())
          }
        }
        if (this.kind === CheckKind.Signal && !this.vm.target) {
          ForEach(this.vm.devices, (device: ScannedDevice) => {
            Button(device.displayName + ' · ' + device.rssi + ' dBm').onClick(() => {
              this.vm.select(device.deviceId, device.displayName);
            })
          }, (device: ScannedDevice) => device.deviceId)
        }
      }
    }.width('100%')
  }
}
