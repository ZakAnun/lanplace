import { describe, it, expect } from '@ohos/hypium';
import { CheckKind, CheckState } from 'foundation';
import { ScannedDevice } from 'connectivity';
import { CheckRepository } from '../main/ets/data/CheckRepository';
import { CheckSource } from '../main/ets/domain/DiagnosticRepository';
import { Clock } from '../main/ets/domain/RunCheck';
import { DiagnosticsViewModel } from '../main/ets/presentation/DiagnosticsViewModel';

class FakeClock implements Clock {
  time: number = 0;
  due: number = -1;
  task: () => void = () => {};

  schedule(ms: number, task: () => void): () => void {
    this.due = this.time + ms;
    this.task = task;
    return () => { this.due = -1; };
  }

  advance(ms: number): void {
    this.time += ms;
    if (this.due >= 0 && this.time >= this.due) {
      this.due = -1;
      this.task();
    }
  }
}

class FakeSource implements CheckSource {
  starts: boolean = true;
  ready: CheckState = CheckState.Passed;
  progress: (pending: number, failed: number) => void = () => {};
  stops: number = 0;
  sample: (id: string, rssi: number) => void = () => {};
  fail: () => void = () => {};

  async prepare(kind: CheckKind): Promise<CheckState> {
    return this.ready;
  }

  start(kind: CheckKind, devices: (list: ScannedDevice[]) => void, ipp: (count: number) => void,
    sample: (id: string, rssi: number) => void, failed: () => void,
    progress?: (pending: number, failed: number) => void): boolean {
    this.progress = progress ?? (() => {});
    this.sample = sample;
    this.fail = failed;
    return this.starts;
  }

  stop(): void {
    this.stops++;
  }
}

export default function runCheckTest(): void {
  describe('RunCheck', () => {
    it('distinguishesIppResolutionFailureTimeoutAndEmpty', 0, async () => {
      const clock = new FakeClock();
      const source = new FakeSource();
      const vm = new DiagnosticsViewModel(clock);
      await vm.run(CheckKind.Printer, new CheckRepository(source));
      source.progress(0, 1);
      clock.advance(10000);
      expect(vm.state).assertEqual(CheckState.Unresolved);
      expect(vm.result?.metrics.failed).assertEqual(1);
      const stale = source.progress;
      await vm.run(CheckKind.Printer, new CheckRepository(source));
      source.progress(1, 0);
      clock.advance(10000);
      expect(vm.state).assertEqual(CheckState.Timeout);
      await vm.run(CheckKind.Printer, new CheckRepository(source));
      stale(0, 3);
      clock.advance(10000);
      expect(vm.state).assertEqual(CheckState.Empty);
      expect(vm.result?.metrics.steps.resolution).assertEqual(CheckState.NotRun);
    });
    it('neverReportsDeniedOrUnknownAsSuccess', 0, async () => {
      const clock = new FakeClock();
      const source = new FakeSource();
      const vm = new DiagnosticsViewModel(clock);
      source.ready = CheckState.Denied;
      await vm.run(CheckKind.Bluetooth, new CheckRepository(source));
      expect(vm.result?.metrics.steps.permission).assertEqual(CheckState.Denied);
      expect(vm.result?.metrics.steps.discovery).assertEqual(CheckState.NotRun);
      source.ready = CheckState.Unknown;
      await vm.run(CheckKind.Printer, new CheckRepository(source));
      expect(vm.result?.metrics.steps.adapter).assertEqual(CheckState.Unknown);
      expect(vm.result?.metrics.steps.discovery).assertEqual(CheckState.NotRun);
    });
    it('distinguishesEmptyFromFailedStartAndPreservesResultDuringRetry', 0, async () => {
      const clock = new FakeClock();
      const source = new FakeSource();
      const vm = new DiagnosticsViewModel(clock);
      await vm.run(CheckKind.Bluetooth, new CheckRepository(source));
      clock.advance(10000);
      expect(vm.result?.state).assertEqual(CheckState.Empty);
      expect(vm.result?.metrics.count).assertEqual(0);
      source.starts = false;
      const retry = vm.run(CheckKind.Bluetooth, new CheckRepository(source));
      expect(vm.result?.state).assertEqual(CheckState.Empty);
      await retry;
      expect(vm.state).assertEqual(CheckState.Failed);
      expect(vm.previous?.state).assertEqual(CheckState.Empty);
      expect(vm.result?.metrics.count === undefined).assertTrue();
    });
    it('timesOutPreparationAndIgnoresLateSuccess', 0, async () => {
      const clock = new FakeClock();
      const vm = new DiagnosticsViewModel(clock);
      const pending = vm.run(CheckKind.Printer, new CheckRepository(new FakeSource()));
      clock.advance(30000);
      await pending;
      expect(vm.state).assertEqual(CheckState.Timeout);
      expect(vm.running).assertFalse();
    });
    it('cancelsAndRejectsStaleCallbacks', 0, async () => {
      const clock = new FakeClock();
      const source = new FakeSource();
      const vm = new DiagnosticsViewModel(clock);
      await vm.run(CheckKind.Bluetooth, new CheckRepository(source));
      const fail = source.fail;
      const finish = clock.task;
      vm.cancel();
      expect(vm.state).assertEqual(CheckState.Cancelled);
      expect(source.stops).assertEqual(1);
      await vm.run(CheckKind.Bluetooth, new CheckRepository(source));
      fail();
      finish();
      expect(vm.running).assertTrue();
      vm.cancel();
    });
    it('samplesOnlyTargetForTwentySecondsAndResetsOnChange', 0, async () => {
      const clock = new FakeClock();
      const source = new FakeSource();
      const vm = new DiagnosticsViewModel(clock);
      vm.select('one', 'One');
      await vm.run(CheckKind.Signal, new CheckRepository(source));
      source.sample('two', -90);
      for (let i = 0; i < 5; i++) {
        source.sample('one', -50);
      }
      clock.advance(19999);
      expect(vm.running).assertTrue();
      clock.advance(1);
      expect(vm.first?.count).assertEqual(5);
      await vm.run(CheckKind.Signal, new CheckRepository(source));
      source.sample('one', -80);
      vm.cancel();
      expect(vm.first?.median).assertEqual(-50);
      await vm.run(CheckKind.Signal, new CheckRepository(source));
      clock.advance(20000);
      expect(vm.result?.metrics.positionB?.count).assertEqual(0);
      expect(vm.state).assertEqual(CheckState.Insufficient);
      vm.select('two', 'Two');
      expect(vm.first === undefined).assertTrue();
      expect(vm.result === undefined).assertTrue();
    });
  });
}
