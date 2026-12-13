import { describe, it, expect } from '@ohos/hypium';
import { DeviceLinkState } from 'connectivity';
import { HomeInventoryDevice, InventoryDeviceKind } from '../main/ets/features/discovery/domain/HomeInventoryDevice';
import { InventoryRepository } from '../main/ets/features/discovery/domain/InventoryRepository';
import { InventoryUiPhase, InventoryViewModel } from '../main/ets/features/discovery/presentation/InventoryViewModel';

class TestPort implements InventoryRepository {
  ble: boolean = false;
  lan: boolean = false;
  stopped: number = 0;
  demo: boolean = false;
  update: (list: HomeInventoryDevice[]) => void = () => {};
  rows: HomeInventoryDevice[] = [{
    deviceKey: 'lan:printer', kind: InventoryDeviceKind.Lan, displayName: 'printer',
    detailLine: '', extraLine: '', rssi: 0, linkState: DeviceLinkState.Discovered
  }];

  snapshot(): HomeInventoryDevice[] {
    return this.rows.slice();
  }

  start(ble: boolean, lan: boolean, update: (list: HomeInventoryDevice[]) => void,
    complete: () => void): boolean {
    this.ble = ble;
    this.lan = lan;
    this.update = update;
    update(this.snapshot());
    return true;
  }

  stop(): void {
    this.stopped++;
  }

  isDemo(): boolean {
    return this.demo;
  }
}

export default function inventoryVmTest(): void {
  describe('InventoryViewModel', () => {
    it('usesLanOnlyAndRetainsSnapshotAfterStop', 0, () => {
      const port = new TestPort();
      const vm = new InventoryViewModel(port);
      expect(vm.start(false, true)).assertTrue();
      expect(port.ble).assertFalse();
      expect(port.lan).assertTrue();
      vm.stop();
      vm.stop();
      port.update([]);
      expect(port.stopped).assertEqual(1);
      expect(vm.phase).assertEqual(InventoryUiPhase.Results);
      expect(vm.devices.length).assertEqual(1);
      vm.refresh();
      expect(vm.find('lan:printer')?.displayName).assertEqual('printer');
      port.rows = [];
      expect(vm.find('lan:printer') === undefined).assertTrue();
    });
    it('keepsIppSelectionLocalAndClearsIt', 0, () => {
      const vm = new InventoryViewModel(new TestPort());
      vm.selectPrinter({ key: 'lan:p', name: 'IPP', serviceTypes: ['_ipp._tcp'],
        host: '192.0.2.1', port: 631, txt: '' });
      expect(vm.find('lan:p')?.displayName).assertEqual('IPP');
      expect(new InventoryViewModel(new TestPort()).find('lan:p') === undefined).assertTrue();
      vm.clearPrinter();
      expect(vm.find('lan:p') === undefined).assertTrue();
    });
  });
}
