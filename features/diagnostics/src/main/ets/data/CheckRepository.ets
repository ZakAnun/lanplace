import { CheckState } from 'foundation';
import { ScannedDevice } from 'connectivity';

import { CheckObserver, DiagnosticRepository } from '../domain/DiagnosticRepository';

export interface CheckSource {
  prepare(kind: string): Promise<CheckState>;
  start(kind: string, devices: (list: ScannedDevice[]) => void, ipp: (count: number) => void,
    sample: (id: string, rssi: number) => void, failed: () => void): boolean;
  stop(): void;
}

export class CheckRepository implements DiagnosticRepository {
  private source: CheckSource;

  constructor(source: CheckSource) {
    this.source = source;
  }

  prepare(kind: string): Promise<CheckState> {
    return this.source.prepare(kind);
  }

  discover(kind: string, observer: CheckObserver): boolean {
    return this.source.start(kind, observer.devices, observer.ipp, observer.sample, observer.failed);
  }

  stop(): void {
    this.source.stop();
  }
}
