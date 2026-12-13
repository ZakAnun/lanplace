import { PrinterResult } from '../domain/DiagnosticRepository';
import { CheckKind, CheckState, PositionStats, ReportDraft } from 'foundation';
import { ScannedDevice } from 'connectivity';
import { CheckSource, CheckRepository } from '../data/CheckRepository';
import { RunCheck, Clock, SystemClock, CheckResult } from '../domain/RunCheck';

@ObservedV2
export class DiagnosticsViewModel {
  @Trace running: boolean = false;
  @Trace preparing: boolean = false;
  @Trace printers: PrinterResult[] = [];
  @Trace devices: ScannedDevice[] = [];
  @Trace target: string = '';
  @Trace name: string = '';
  @Trace first: PositionStats | undefined = undefined;
  @Trace state: CheckState = CheckState.NotRun;
  @Trace previous: CheckResult | undefined = undefined;
  @Trace result: CheckResult | undefined = undefined;
  private current?: RunCheck;
  private clock: Clock;

  constructor(clock: Clock = new SystemClock()) {
    this.clock = clock;
  }

  select(target: string, name: string): void {
    this.cancel();
    this.previous = undefined;
    this.target = target;
    this.name = name;
    this.state = CheckState.NotRun;
    this.first = undefined;
    this.result = undefined;
    this.devices = [];
  }

  cancel(): void {
    if (this.current) {
      this.current.cancel();
      this.current = undefined;
      this.running = false;
      this.preparing = false;
      this.state = CheckState.Cancelled;
    }
  }

  async run(kind: CheckKind, source: CheckSource): Promise<void> {
    if (this.running) {
      return;
    }
    const attempt = new RunCheck(new CheckRepository(source), this.clock);
    this.current = attempt;
    this.running = true;
    this.preparing = true;
    this.devices = [];
    this.printers = [];
    await attempt.execute(kind, this.target, this.first, {
      printers: (rows: PrinterResult[]) => { this.printers = rows; },
      started: () => { this.preparing = false; },
      devices: (list: ScannedDevice[]) => { this.devices = list; },
      done: (result: CheckResult) => {
        this.current = undefined;
        this.running = false;
        this.preparing = false;
        this.state = result.state;
        const a = result.metrics.positionA;
        if (a && !result.metrics.positionB && result.state === CheckState.Passed) {
          this.first = a;
          this.result = undefined;
        } else {
          this.previous = this.result;
          this.result = result;
        }
      }
    });
  }

  draft(summary: string, note: string): ReportDraft | undefined {
    const result = this.result;
    if (!result || this.running) {
      return undefined;
    }
    return { kind: result.kind, createdAt: result.createdAt, metrics: result.metrics, summary, note };
  }
}
