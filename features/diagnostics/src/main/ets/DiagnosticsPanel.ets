import { ReportDraft } from 'foundation';
import { ScannedDevice } from 'connectivity';
import { compareSignal, describeSignal, signalStats, SignalStats } from './Signal';

export interface CheckSource {
  prepare(kind: string): Promise<string>;
  start(kind: string, devices: (list: ScannedDevice[]) => void, ipp: (count: number) => void,
    sample: (id: string, rssi: number) => void, failed: () => void): boolean;
  stop(): void;
}

@ComponentV2
export struct DiagnosticsPanel {
  @Param english: boolean = false;
  @Param kind: string = 'ble';
  @Param active: boolean = true;
  @Param source: CheckSource | undefined = undefined;
  @Event onSave: (draft: ReportDraft) => void = () => {};
  @Local running: boolean = false;
  @Local status: string = '';
  @Local result: string = '';
  @Local devices: ScannedDevice[] = [];
  @Local target: string = '';
  @Local first: SignalStats | undefined = undefined;
  @Local note: string = '';
  private timer: number = -1;
  private generation: number = 0;
  private captured: number = 0;

  @Monitor('active')
  private visibilityChanged(): void {
    if (!this.active && this.running) {
      this.cancel();
    }
  }

  aboutToDisappear(): void {
    this.cancel();
  }

  private cancel(): void {
    this.generation++;
    clearTimeout(this.timer);
    this.source?.stop();
    this.running = false;
    this.status = this.label($r('app.string.diagnostics_interrupted'));
  }

  private finish(text: string): void {
    clearTimeout(this.timer);
    this.generation++;
    this.source?.stop();
    this.running = false;
    this.status = '';
    this.captured = Date.now();
    this.result = text;
  }

  private async run(): Promise<void> {
    if (this.running || !this.active || !this.source) {
      return;
    }
    const token = ++this.generation;
    this.running = true;
    this.result = '';
    const measuring = this.kind === 'signal' && this.target.length > 0;
    this.status = this.label($r('app.string.diagnostics_prepare'));
    try {
      const reason = await this.source.prepare(this.kind);
      if (token !== this.generation) {
        return;
      }
      if (reason) {
        this.finish(reason);
        return;
      }
      const samples: number[] = [];
      let count = 0;
      if (!measuring) {
        this.devices = [];
      }
      const started = this.source.start(this.kind, (list: ScannedDevice[]) => {
        if (token === this.generation && !measuring) {
          count = list.length;
          if (this.kind === 'signal') {
            this.devices = list;
          }
        }
      }, (n: number) => {
        if (token === this.generation) {
          count = n;
        }
      }, (id: string, rssi: number) => {
        if (token === this.generation && measuring && id === this.target) {
          samples.push(rssi);
        }
      }, () => {
        if (token === this.generation) {
          this.finish(this.label($r('app.string.diagnostics_failed')));
        }
      });
      if (token !== this.generation) {
        this.source.stop();
        return;
      }
      if (!started) {
        this.finish(this.label($r('app.string.diagnostics_failed')));
        return;
      }
      this.status = measuring ? this.label($r('app.string.diagnostics_measuring')) : this.label($r('app.string.diagnostics_waiting'));
      this.timer = setTimeout(() => {
        if (token !== this.generation) {
          return;
        }
        if (measuring) {
          const stats = signalStats(samples);
          const english = this.english;
          if (!this.first) {
            if (stats.count >= 5) {
              this.first = stats;
              this.finish('');
              this.status = describeSignal('A', stats, english) + this.label($r('app.string.diagnostics_move_b'));
            } else {
              this.finish(describeSignal('A', stats, english) + this.label($r('app.string.diagnostics_insufficient')));
            }
          } else {
            this.finish(describeSignal('A', this.first, english) + '\n' + describeSignal('B', stats, english) +
              '\n' + compareSignal(this.first, stats, english));
          }
        } else if (this.kind === 'ipp') {
          this.finish(this.label($r('app.string.diagnostics_wifi')) + (count > 0 ? this.label($r('app.string.diagnostics_resolved')) + count + this.label($r('app.string.diagnostics_addresses')) :
            this.label($r('app.string.diagnostics_no_ipp'))));
        } else {
          this.finish(this.label($r('app.string.diagnostics_enabled')) + (count > 0 ? this.label($r('app.string.diagnostics_found')) + count + this.label($r('app.string.diagnostics_broadcasts')) :
            this.label($r('app.string.diagnostics_none'))));
        }
      }, measuring ? 20000 : 10000);
    } catch (_) {
      if (token === this.generation) {
        this.finish(this.label($r('app.string.diagnostics_incomplete')));
      }
    }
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
      if (this.status) {
        Text(this.status)
      }
      if (this.running) {
        Button(this.label($r('app.string.diagnostics_stop'))).onClick(() => this.cancel())
      } else {
        Button(this.kind !== 'signal' ? this.label($r('app.string.diagnostics_start')) : !this.target ? this.label($r('app.string.diagnostics_search')) : this.first ? this.label($r('app.string.diagnostics_b')) : this.label($r('app.string.diagnostics_a')))
          .onClick(() => this.run())
        if (this.kind === 'signal' && this.target) {
          Button(this.label($r('app.string.diagnostics_reset'))).onClick(() => {
            this.target = '';
            this.first = undefined;
            this.result = '';
            this.status = '';
            this.devices = [];
          })
        }
        if (this.result) {
          Text(this.result).fontSize(18).width('100%')
          if (this.kind !== 'signal' || this.target) {
            TextInput({ placeholder: this.label($r('app.string.diagnostics_note')), text: this.note })
              .maxLength(120).onChange((value: string) => { this.note = value; })
            Button(this.label($r('app.string.diagnostics_save'))).onClick(() => this.onSave({
              kind: this.kind, createdAt: this.captured, summary: this.result, note: this.note
            }))
          }
        }
        if (this.kind === 'signal' && !this.target) {
          ForEach(this.devices, (device: ScannedDevice) => {
            Button(device.displayName + ' · ' + device.rssi + ' dBm').onClick(() => {
              this.target = device.deviceId;
              this.status = this.label($r('app.string.diagnostics_selected')) + device.displayName + this.label($r('app.string.diagnostics_move_a'));
              this.result = '';
            })
          }, (device: ScannedDevice) => device.deviceId)
        }
      }
    }.width('100%')
  }
}
