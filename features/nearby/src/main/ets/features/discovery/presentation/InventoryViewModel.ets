import { common } from '@kit.AbilityKit';
import { BleScanCoordinator, ScanUiLabels, LanDiscoveredDevice, DeviceLinkState, formatLanExtraLine } from 'connectivity';
import { HomeInventoryCoordinator } from '../data/HomeInventoryCoordinator';
import { HomeInventoryDevice, InventoryDeviceKind } from '../domain/HomeInventoryDevice';
import { ScanFilter, ScanFilterHolder } from '../../advert/domain/ScanFilter';

export enum InventoryUiPhase {
  Scanning,
  Results
}

export interface InventoryPort {
  snapshot(): HomeInventoryDevice[];
  start(ble: boolean, lan: boolean, update: (rows: HomeInventoryDevice[]) => void, complete: () => void): boolean;
  stop(): void;
}

class CoordinatorPort implements InventoryPort {
  private context?: common.Context;

  constructor(context?: common.Context) {
    this.context = context;
  }

  snapshot(): HomeInventoryDevice[] {
    return HomeInventoryCoordinator.snapshotDevices();
  }

  start(ble: boolean, lan: boolean, update: (rows: HomeInventoryDevice[]) => void, complete: () => void): boolean {
    return this.context !== undefined && HomeInventoryCoordinator.start(this.context, update, complete, ble, lan);
  }

  stop(): void {
    HomeInventoryCoordinator.stop(false);
  }
}

@Observed
export class InventoryViewModel {
  devices: HomeInventoryDevice[] = [];
  phase: InventoryUiPhase = InventoryUiPhase.Results;
  private revision: number = 0;

  private port: InventoryPort;

  constructor(port: InventoryPort = new CoordinatorPort()) {
    this.port = port;
  }

  initialize(context: common.Context): ScanFilter {
    this.port = new CoordinatorPort(context);
    ScanUiLabels.load(context);
    this.refresh();
    return ScanFilterHolder.current();
  }

  applyFilter(filter: ScanFilter): void {
    ScanFilterHolder.set(filter);
    this.refresh();
  }

  refresh(): void {
    this.devices = this.port.snapshot();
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
    return this.port.snapshot().find((item: HomeInventoryDevice) => item.deviceKey === key);
  }

  isDemo(): boolean {
    return BleScanCoordinator.useMockScan();
  }

  start(ble: boolean, lan: boolean): boolean {
    if ((!ble && !lan) || this.phase === InventoryUiPhase.Scanning) {
      return false;
    }
    const token = ++this.revision;
    this.phase = InventoryUiPhase.Scanning;
    try {
      const started = this.port.start(ble, lan, (rows: HomeInventoryDevice[]) => {
        if (token === this.revision) {
          this.devices = rows.slice();
        }
      }, () => {
        if (token === this.revision) {
          this.phase = InventoryUiPhase.Results;
        }
      });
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
      this.port.stop();
    }
    this.phase = InventoryUiPhase.Results;
  }
}
