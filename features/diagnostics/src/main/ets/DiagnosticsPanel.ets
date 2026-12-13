import { CheckState, ReportDraft } from 'foundation';
import { ScannedDevice } from 'connectivity';
import { compareSignal, describeSignal } from './domain/Signal';
import { CheckSource } from './data/CheckRepository';
import { DiagnosticsViewModel } from './presentation/DiagnosticsViewModel';

@ComponentV2
export struct DiagnosticsPanel {
  @Param english: boolean = false;
  @Param kind: string = 'ble';
  @Param active: boolean = true;
  @Param source: CheckSource | undefined = undefined;
  @Event onSave: (draft: ReportDraft) => void = () => {};
  @Local vm: DiagnosticsViewModel = new DiagnosticsViewModel();
  @Local note: string = '';

  @Monitor('active')
  private visibilityChanged(): void {
    if (!this.active) {
      this.vm.cancel();
    }
  }

  aboutToDisappear(): void {
    this.vm.cancel();
  }

  private run(): void {
    if (this.active && this.source) {
      this.vm.run(this.kind, this.source);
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

  private summary(): string {
    const result = this.vm.result;
    if (!result) {
      return '';
    }
    switch (result.state) {
      case CheckState.Denied:
        return this.label($r('app.string.diagnostics_denied'));
      case CheckState.Disabled:
        return result.kind === 'ipp' ? this.label($r('app.string.diagnostics_wifi_off')) :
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
    if (result.kind === 'ipp') {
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
      Text(this.kind === 'signal' ? this.label($r('app.string.diagnostics_signal_hint')) :
        this.kind === 'ipp' ? this.label($r('app.string.diagnostics_ipp_hint')) : this.label($r('app.string.diagnostics_ble_hint')))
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
        Button(this.kind !== 'signal' ? this.label($r('app.string.diagnostics_start')) : !this.vm.target ? this.label($r('app.string.diagnostics_search')) : this.vm.first ? this.label($r('app.string.diagnostics_b')) : this.label($r('app.string.diagnostics_a')))
          .onClick(() => this.run())
        if (this.kind === 'signal' && this.vm.target) {
          Button(this.label($r('app.string.diagnostics_reset'))).onClick(() => {
            this.vm.select('', '');
            this.note = '';
          })
        }
        if (this.vm.result) {
          Text(this.summary()).fontSize(18).width('100%')
          if (this.kind !== 'signal' || this.vm.target) {
            TextInput({ placeholder: this.label($r('app.string.diagnostics_note')), text: this.note })
              .maxLength(120).onChange((value: string) => { this.note = value; })
            Button(this.label($r('app.string.diagnostics_save'))).onClick(() => this.save())
          }
        }
        if (this.kind === 'signal' && !this.vm.target) {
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
