import { common } from '@kit.AbilityKit';
import { BleScanCoordinator, ScanUiLabels, LanDiscoveredDevice, DeviceLinkState, formatLanExtraLine } from 'connectivity';
import { HomeInventoryCoordinator } from '../data/HomeInventoryCoordinator';
import { HomeInventoryDevice, InventoryDeviceKind } from '../domain/HomeInventoryDevice';
import { ScanFilter, ScanFilterHolder } from '../../advert/domain/ScanFilter';

export enum InventoryUiPhase {
  Scanning,
  Results
}

@Observed
export class InventoryViewModel {
  devices: HomeInventoryDevice[] = [];
  phase: InventoryUiPhase = InventoryUiPhase.Results;
  private revision: number = 0;

  initialize(context: common.Context): ScanFilter {
    ScanUiLabels.load(context);
    this.refresh();
    return ScanFilterHolder.current();
  }

  applyFilter(filter: ScanFilter): void {
    ScanFilterHolder.set(filter);
    this.refresh();
  }

  refresh(): void {
    this.devices = HomeInventoryCoordinator.snapshotDevices();
  }

  private selectedPrinter?: HomeInventoryDevice;

  selectPrinter(device: LanDiscoveredDevice): void {
    this.selectedPrinter = {
      deviceKey: device.deviceKey, displayName: device.displayName, kind: InventoryDeviceKind.Lan,
      detailLine: device.hostAddress + ':' + device.port,
      extraLine: formatLanExtraLine(device.serviceTypes, device.txtLine),
      rssi: 0, linkState: DeviceLinkState.Discovered
    };
  }

  clearPrinter(): void {
    this.selectedPrinter = undefined;
  }

  find(key: string): HomeInventoryDevice | undefined {
    if (this.selectedPrinter?.deviceKey === key) {
      return this.selectedPrinter;
    }
    return HomeInventoryCoordinator.snapshotDevices().find((item: HomeInventoryDevice) => item.deviceKey === key);
  }

  isDemo(): boolean {
    return BleScanCoordinator.useMockScan();
  }

  start(context: common.Context, ble: boolean, lan: boolean): boolean {
    if ((!ble && !lan) || HomeInventoryCoordinator.isScanning()) {
      return false;
    }
    const token = ++this.revision;
    this.phase = InventoryUiPhase.Scanning;
    try {
      const started = HomeInventoryCoordinator.start(context, (rows: HomeInventoryDevice[]) => {
        if (token === this.revision) {
          this.devices = rows.slice();
        }
      }, () => {
        if (token === this.revision) {
          this.phase = InventoryUiPhase.Results;
        }
      }, ble, lan);
      if (started) {
        return true;
      }
    } catch (_) {
      // The page shows the same retry action for unavailable transports.
    }
    this.phase = InventoryUiPhase.Results;
    return false;
  }

  stop(): void {
    this.revision++;
    if (this.phase === InventoryUiPhase.Scanning) {
      HomeInventoryCoordinator.stop(false);
    }
    this.phase = InventoryUiPhase.Results;
  }
}
