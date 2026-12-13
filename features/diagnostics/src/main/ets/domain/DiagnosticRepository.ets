import { CheckKind, CheckState } from 'foundation';
import { ScannedDevice } from 'connectivity';

/** Transient, never included in a report or a share payload. */
export interface PrinterResult {
  key: string;
  name: string;
  seenAt: number;
}

export interface CheckObserver {
  progress: (pending: number, failed: number) => void;
  printers: (rows: PrinterResult[]) => void;
  devices: (list: ScannedDevice[]) => void;
  ipp: (count: number) => void;
  sample: (id: string, rssi: number) => void;
  failed: () => void;
}

export interface DiagnosticRepository {
  prepare(kind: CheckKind): Promise<CheckState>;
  discover(kind: CheckKind, observer: CheckObserver): boolean;
  stop(): void;
}
