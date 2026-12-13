import { CheckMetrics, CheckState, CheckKind, PositionStats } from 'foundation';
import { ScannedDevice } from 'connectivity';
import { DiagnosticRepository, PrinterResult } from './DiagnosticRepository';
import { SignalMeasurement } from './Signal';

export interface Clock {
  schedule(ms: number, task: () => void): () => void;
}

export class SystemClock implements Clock {
  schedule(ms: number, task: () => void): () => void {
    const id = setTimeout(task, ms);
    return () => clearTimeout(id);
  }
}

export interface CheckResult {
  kind: CheckKind;
  createdAt: number;
  state: CheckState;
  metrics: CheckMetrics;
}

export interface CheckEvents {
  printers: (rows: PrinterResult[]) => void;
  started: () => void;
  devices: (list: ScannedDevice[]) => void;
  done: (result: CheckResult) => void;
}

// One instance per attempt. Closing before stop also rejects synchronous stop callbacks.
export class RunCheck {
  private repository: DiagnosticRepository;
  private clock: Clock;
  private closed: boolean = false;
  private clear: () => void = () => {};
  private metrics: CheckMetrics = {
    schemaVersion: 1,
    steps: { permission: CheckState.NotRun, adapter: CheckState.NotRun,
      discovery: CheckState.NotRun, resolution: CheckState.NotRun }
  };

  constructor(repository: DiagnosticRepository, clock: Clock) {
    this.repository = repository;
    this.clock = clock;
  }

  cancel(): void {
    if (!this.closed) {
      this.closed = true;
      this.clear();
      this.repository.stop();
    }
  }

  async execute(kind: CheckKind, target: string, first: PositionStats | undefined, events: CheckEvents): Promise<void> {
    const steps = this.metrics.steps;
    const printer = kind === CheckKind.Printer;
    const measurement = kind === CheckKind.Signal && target ? new SignalMeasurement(target) : undefined;
    const finish = (state: CheckState): void => {
      if (this.closed) {
        return;
      }
      this.cancel();
      events.done({ kind, state, createdAt: Date.now(), metrics: this.metrics });
    };
    this.clear = this.clock.schedule(30000, () => {
      if (!this.closed && steps.adapter === CheckState.NotRun) {
        if (printer) {
          steps.adapter = CheckState.Timeout;
        } else {
          steps.permission = CheckState.Timeout;
        }
        finish(CheckState.Timeout);
      }
    });
    try {
      const ready = await this.repository.prepare(kind);
      if (this.closed) {
        return;
      }
      this.clear();
      if (!printer) {
        steps.permission = ready === CheckState.Passed || ready === CheckState.Disabled ? CheckState.Passed : ready;
      }
      if (printer || steps.permission === CheckState.Passed) {
        steps.adapter = ready;
      }
      if (ready !== CheckState.Passed) {
        finish(ready);
        return;
      }
      let count = 0;
      let pending = 0;
      let unresolved = 0;
      const failed = (): void => {
        if (!this.closed) {
          steps.discovery = CheckState.Failed;
          finish(CheckState.Failed);
        }
      };
      const started = this.repository.discover(kind, {
        devices: (list: ScannedDevice[]) => {
          if (!this.closed && !measurement) {
            count = list.length;
            if (kind === CheckKind.Signal) {
              events.devices(list);
            }
          }
        },
        progress: (waiting: number, failedCount: number) => {
          if (!this.closed) {
            pending = waiting;
            unresolved = failedCount;
          }
        },
        printers: (rows: PrinterResult[]) => {
          if (!this.closed) {
            events.printers(rows);
          }
        },
        ipp: (n: number) => {
          if (!this.closed) {
            count = n;
          }
        },
        sample: (id: string, rssi: number) => {
          if (!this.closed) {
            measurement?.record(id, rssi);
          }
        },
        failed
      });
      if (!started || this.closed) {
        failed();
        return;
      }
      events.started();
      this.clear = this.clock.schedule(measurement ? 20000 : 10000, () => {
        if (this.closed) {
          return;
        }
        if (measurement) {
          const stats = measurement.finish();
          this.metrics.positionA = first ?? stats;
          if (first) {
            this.metrics.positionB = stats;
          }
          steps.discovery = stats.count >= 5 ? CheckState.Passed : CheckState.Insufficient;
        } else {
          this.metrics.count = count;
          steps.discovery = count > 0 ? CheckState.Passed : CheckState.Empty;
          if (printer) {
            this.metrics.failed = unresolved;
            this.metrics.pending = pending;
            if (pending > 0 || unresolved > 0) {
              steps.discovery = CheckState.Passed;
              steps.resolution = pending > 0 ? CheckState.Timeout : CheckState.Unresolved;
              finish(steps.resolution);
              return;
            }
            steps.resolution = count > 0 ? CheckState.Passed : CheckState.NotRun;
          }
        }
        finish(steps.discovery);
      });
    } catch (_) {
      if (!this.closed) {
        if (steps.adapter === CheckState.Passed) {
          steps.discovery = CheckState.Failed;
        } else if (printer) {
          steps.adapter = CheckState.Unknown;
        } else {
          steps.permission = CheckState.Unknown;
        }
        finish(steps.discovery === CheckState.Failed ? CheckState.Failed : CheckState.Unknown);
      }
    }
  }
}
