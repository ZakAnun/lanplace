import { CheckState } from 'foundation';
import { ScannedDevice } from 'connectivity';

export interface CheckObserver {
  devices: (list: ScannedDevice[]) => void;
  ipp: (count: number) => void;
  sample: (id: string, rssi: number) => void;
  failed: () => void;
}

export interface DiagnosticRepository {
  prepare(kind: string): Promise<CheckState>;
  discover(kind: string, observer: CheckObserver): boolean;
  stop(): void;
}
