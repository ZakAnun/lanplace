import { CheckMetrics, CheckState, PositionStats } from 'foundation';

const states: CheckState[] = [CheckState.NotRun, CheckState.Passed, CheckState.Denied, CheckState.Disabled,
  CheckState.Unknown, CheckState.Failed, CheckState.Empty, CheckState.Timeout, CheckState.Cancelled,
  CheckState.Insufficient, CheckState.Unresolved];

function validCount(value?: number): boolean {
  return value === undefined || (Number.isSafeInteger(value) && value >= 0);
}

function position(value?: PositionStats): PositionStats | undefined {
  if (value === undefined) {
    return undefined;
  }
  const stats: PositionStats = { count: value.count, low: value.low, q1: value.q1,
    median: value.median, q3: value.q3, high: value.high };
  const ordered = [stats.low, stats.q1, stats.median, stats.q3, stats.high];
  if (stats.count === undefined || !validCount(stats.count) ||
    !ordered.every((v: number, i: number) => Number.isFinite(v) && (i === 0 || v >= ordered[i - 1])) ||
    (stats.count === 0 ? stats.low !== 0 || stats.high !== 0 : stats.low < -127 || stats.high >= 0)) {
    throw new Error('Invalid position');
  }
  return stats;
}

// Rebuild the allowlist at both boundaries so additional JSON keys never enter a report.
function validated(value: CheckMetrics): CheckMetrics {
  const steps = value.steps;
  const schemaVersion = value.schemaVersion ?? 1;
  if (![steps.permission, steps.adapter, steps.discovery, steps.resolution]
    .every((state: CheckState) => states.includes(state)) ||
    !validCount(value.count) || !validCount(value.pending) || !validCount(value.failed) ||
    !Number.isSafeInteger(schemaVersion) || schemaVersion !== 1) {
    throw new Error('Invalid metrics');
  }
  return {
    schemaVersion,
    steps: { permission: steps.permission, adapter: steps.adapter, discovery: steps.discovery,
      resolution: steps.resolution },
    count: value.count, pending: value.pending, failed: value.failed,
    positionA: position(value.positionA), positionB: position(value.positionB)
  };
}

export function encodeMetrics(value: CheckMetrics): string {
  return JSON.stringify(validated(value));
}

export function decodeMetrics(raw: string | null): CheckMetrics | undefined {
  try {
    return raw ? validated(JSON.parse(raw) as CheckMetrics) : undefined;
  } catch (_) {
    return undefined;
  }
}

export function delta(previous: number | undefined, current: number): string {
  if (previous === undefined) {
    return current.toString();
  }
  const change = current - previous;
  return previous + ' → ' + current + ' (' + (change > 0 ? '+' : '') + change + ')';
}
