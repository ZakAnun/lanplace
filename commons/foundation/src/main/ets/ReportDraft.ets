export enum CheckKind {
  Bluetooth = 'ble',
  Printer = 'ipp',
  Signal = 'signal'
}

export function parseCheckKind(value: string): CheckKind | undefined {
  if (value === CheckKind.Bluetooth || value === CheckKind.Printer || value === CheckKind.Signal) {
    return value as CheckKind;
  }
  return undefined;
}

export enum CheckState {
  NotRun = 'notRun',
  Passed = 'passed',
  Denied = 'denied',
  Disabled = 'disabled',
  Unknown = 'unknown',
  Failed = 'failed',
  Empty = 'empty',
  Timeout = 'timeout',
  Cancelled = 'cancelled',
  Insufficient = 'insufficient',
  Unresolved = 'unresolved'
}

export interface CheckSteps {
  permission: CheckState;
  adapter: CheckState;
  discovery: CheckState;
  resolution: CheckState;
}

export interface PositionStats {
  count: number;
  median: number;
  low: number;
  high: number;
  q1: number;
  q3: number;
}

/** Only aggregate facts may cross the reporting boundary. */
export interface CheckMetrics {
  /** Version of the serialized aggregate payload, independent of the RDB schema. */
  schemaVersion: number;
  steps: CheckSteps;
  count?: number;
  pending?: number;
  failed?: number;
  positionA?: PositionStats;
  positionB?: PositionStats;
}

export interface ReportDraft {
  kind: CheckKind;
  createdAt: number;
  summary: string;
  note?: string;
  sourceId?: number;
  /** Absent for legacy v1 reports. */
  metrics?: CheckMetrics;
}
