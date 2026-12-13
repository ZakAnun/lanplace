import { PositionStats } from 'foundation';

function quantile(sorted: number[], fraction: number): number {
  const index = (sorted.length - 1) * fraction;
  const left = Math.floor(index);
  return sorted[left] + (sorted[Math.ceil(index)] - sorted[left]) * (index - left);
}

export function signalStats(values: number[]): PositionStats {
  const sorted = values.filter((v: number) => v >= -127 && v < 0 && Number.isInteger(v))
    .sort((a: number, b: number) => a - b);
  const count = sorted.length;
  if (!count) {
    return { count: 0, low: 0, high: 0, median: 0, q1: 0, q3: 0 };
  }
  return { count, low: sorted[0], high: sorted[count - 1], median: quantile(sorted, 0.5),
    q1: quantile(sorted, 0.25), q3: quantile(sorted, 0.75) };
}

export function describeSignal(place: string, stats: PositionStats, english: boolean = false): string {
  if (english) {
    return stats.count === 0 ? place + ' · No usable samples' : place + ' · ' + stats.count +
      ' samples, median ' + stats.median + ' dBm, range ' + stats.low + ' to ' + stats.high + ' dBm';
  }
  return stats.count === 0 ? place + ' · 无有效样本' :
    place + ' · ' + stats.count + ' 个样本，中位 ' + stats.median + ' dBm，范围 ' +
      stats.low + ' 至 ' + stats.high + ' dBm';
}

export function compareSignal(a: PositionStats, b: PositionStats, english: boolean = false): string {
  if (a.count < 5 || b.count < 5) {
    return english ? 'Fewer than 5 valid samples. Check the accessory and repeat.' : '有效样本不足 5 个，请确认设备持续广播后重测。';
  }
  const difference = Math.abs(a.median - b.median);
  if (a.q1 <= b.q3 && b.q1 <= a.q3) {
    return english ? 'Median difference: ' + difference + ' dB. Quartiles overlap. Repeat both measurements.' : '中位信号相差 ' + difference + ' dB，四分位区间重叠，暂不推荐位置。';
  }
  const stronger = a.median > b.median ? 'A' : 'B';
  return english ? stronger + ' was stronger by ' + difference + ' dB. Repeat at ' + stronger + '.' : '本轮中位信号 ' + stronger + ' 强 ' + difference + ' dB，建议在 ' + stronger + ' 复测。';
}

export class SignalMeasurement {
  private target: string;
  private samples: number[] = [];

  constructor(target: string) {
    this.target = target;
  }

  record(id: string, rssi: number): void {
    if (id === this.target) {
      this.samples.push(rssi);
    }
  }

  finish(): PositionStats {
    return signalStats(this.samples);
  }
}
