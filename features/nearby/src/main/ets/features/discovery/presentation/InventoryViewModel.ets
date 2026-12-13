import { common } from '@kit.AbilityKit';
import { ScanUiLabels, DeviceLinkState, formatLanExtraLine } from 'connectivity';
import { HomeInventoryDevice, InventoryDeviceKind } from '../domain/HomeInventoryDevice';
import { InventoryRepository, PrinterSelection } from '../domain/InventoryRepository';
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

  private port?: InventoryRepository;

  constructor(port?: InventoryRepository) {
    this.port = port;
  }

  configure(port: InventoryRepository): void {
    this.port = port;
  }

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
    this.devices = this.port?.snapshot() ?? [];
  }

  private selectedPrinter?: HomeInventoryDevice;

  selectPrinter(device: PrinterSelection): void {
    this.selectedPrinter = {
      deviceKey: device.key, displayName: device.name, kind: InventoryDeviceKind.Lan,
      detailLine: device.host + ':' + device.port,
      extraLine: formatLanExtraLine(device.serviceTypes, device.txt),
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
    return this.port?.snapshot().find((item: HomeInventoryDevice) => item.deviceKey === key);
  }

  isDemo(): boolean {
    return this.port?.isDemo() ?? false;
  }

  start(ble: boolean, lan: boolean): boolean {
    if (!this.port || (!ble && !lan) || this.phase === InventoryUiPhase.Scanning) {
      return false;
    }
    const token = ++this.revision;
    this.phase = InventoryUiPhase.Scanning;
    try {
      const started = this.port?.start(ble, lan, (rows: HomeInventoryDevice[]) => {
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
      this.port?.stop();
    }
    this.phase = InventoryUiPhase.Results;
  }
}
