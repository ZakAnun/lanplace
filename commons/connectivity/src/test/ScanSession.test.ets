import { GattConnectionRegistry } from '../main/ets/features/gatt/data/GattConnectionRegistry';
import { ScanSession, ScanRequest, ScanOwner, ScanListener } from '../main/ets/ScanSession';
import { describe, it, expect } from '@ohos/hypium';

class FakeScan implements ScanRequest, ScanListener {
  updates: number = 0;
  stops: number = 0;
  completions: number = 0;
  writes: number = 0;
  allowed: boolean = true;
  fire: () => void = () => {};
  expire: () => void = () => {};

  start(dispatch: (write: () => void) => void): boolean {
    this.fire = () => dispatch(() => {
      this.writes++;
    });
    this.fire();
    return this.allowed;
  }

  schedule(expire: () => void): () => void {
    this.expire = expire;
    return () => {};
  }

  stop(): void {
    this.stops++;
    this.fire();
  }

  onUpdate(): void {
    this.updates++;
  }

  onComplete(): void {
    this.completions++;
  }
}

export default function scanSessionTest() {
  describe('ScanSession', () => {
    it('isolatesInventoryAndDiagnosticsAcrossSwitches', 0, () => {
      const session = new ScanSession();
      const inventory = new ScanOwner(session);
      const diagnostics = new ScanOwner(session);
      const first = new FakeScan();
      const second = new FakeScan();
      expect(inventory.start(first, first)).assertTrue();
      expect(diagnostics.start(second, second)).assertFalse();
      diagnostics.stop();
      expect(inventory.isScanning()).assertTrue();
      inventory.stop(false);
      expect(diagnostics.start(second, second)).assertTrue();
      inventory.stop();
      first.fire();
      first.expire();
      expect(first.writes).assertEqual(1);
      expect(first.completions).assertEqual(0);
      expect(diagnostics.isScanning()).assertTrue();
      session.stop();
      second.fire();
      expect(second.writes).assertEqual(1);
      expect(second.completions).assertEqual(1);
      expect(diagnostics.isScanning()).assertFalse();
    });

    it('ignoresEventsDuringDetachAndAfterRestart', 0, () => {
      const session = new ScanSession();
      const first = new FakeScan();
      const handle = session.start(first, first);
      handle?.stop();
      const next = new FakeScan();
      session.start(next, next);
      handle?.stop();
      first.fire();
      first.expire();
      expect(first.stops).assertEqual(1);
      expect(first.writes).assertEqual(1);
      expect(first.completions).assertEqual(1);
      expect(session.isScanning()).assertTrue();
      next.expire();
      expect(next.completions).assertEqual(1);
    });

    it('cancelsScanningWithoutChangingGattConnection', 0, () => {
      const session = new ScanSession();
      const request = new FakeScan();
      GattConnectionRegistry.register({ deviceId: 'scan-test', phase: 'Connected' });
      try {
        session.start(request, request);
        session.stop();
        request.fire();
        request.expire();
        expect(request.updates).assertEqual(1);
        expect(request.completions).assertEqual(1);
        expect(GattConnectionRegistry.get('scan-test')?.phase).assertEqual('Connected');
      } finally {
        GattConnectionRegistry.clear();
      }
    });

    it('rejectsDeniedStartAndAllowsRestartInCompletion', 0, () => {
      const session = new ScanSession();
      const denied = new FakeScan();
      denied.allowed = false;
      expect(session.start(denied, denied) === undefined).assertTrue();
      expect(denied.writes).assertEqual(0);
      const first = new FakeScan();
      const next = new FakeScan();
      session.start(first, {
        onUpdate: () => first.onUpdate(),
        onComplete: () => {
          session.start(next, next);
        }
      });
      session.stop();
      first.expire();
      next.fire();
      expect(next.updates).assertEqual(2);
      session.stop(false);
      expect(next.completions).assertEqual(0);
      expect(next.stops).assertEqual(1);
    });
  });
}
