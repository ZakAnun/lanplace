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

/** Implemented by the entry composition root and never by presentation code. */
export interface CheckSource {
  prepare(kind: CheckKind): Promise<CheckState>;
  settings?: () => Promise<boolean>;
  start(kind: CheckKind, devices: (list: ScannedDevice[]) => void, ipp: (count: number) => void,
    sample: (id: string, rssi: number) => void, failed: () => void,
    progress?: (pending: number, failed: number) => void, printers?: (rows: PrinterResult[]) => void): boolean;
  stop(): void;
}
