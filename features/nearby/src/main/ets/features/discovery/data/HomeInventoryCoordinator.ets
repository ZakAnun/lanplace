import { matchesFilter, ScanFilter, ScanFilterHolder, scanFilterTargetOf } from '../../advert/domain/ScanFilter';
import { HomeInventoryDevice, InventoryDeviceKind } from '../domain/HomeInventoryDevice';
import { bleInventoryKey } from '../domain/InventoryDeviceMerge';
import { applyConnectedBadge } from '../domain/mergeRegistryLinkState';
import {
  GattFacade,
  ScanOwner,
  ScanRequest,
  ScanSession,
  formatLanExtraLine,
  AdvertHistory,
  SCAN_TIMEOUT_MS,
  DeviceLinkState,
  ScannedDevice,
  ScanUiLabels,
  BleScanCoordinator,
  BLE_SCAN_STOP_QUIET,
  LanDiscoveredDevice,
  MdnsScanService
} from 'connectivity';
import { common } from '@kit.AbilityKit';

type InventoryUpdateCallback = (devices: HomeInventoryDevice[]) => void;
type InventoryCompleteCallback = () => void;

export class HomeInventoryCoordinator {
  private static session?: ScanOwner;
  private static bleDevices: ScannedDevice[] = [];
  private static lanDevices: LanDiscoveredDevice[] = [];

  static installSession(session: ScanSession): void {
    HomeInventoryCoordinator.session?.stop(false);
    HomeInventoryCoordinator.session = new ScanOwner(session);
  }

  static isScanning(): boolean {
    return HomeInventoryCoordinator.session?.isScanning() ?? false;
  }

  static snapshotDevices(): HomeInventoryDevice[] {
    return HomeInventoryCoordinator.mergeDevices();
  }

  private static mergeDevices(): HomeInventoryDevice[] {
    const merged: HomeInventoryDevice[] = [];
    const filter: ScanFilter = ScanFilterHolder.current();
    for (let i = 0; i < HomeInventoryCoordinator.bleDevices.length; i++) {
      const d = HomeInventoryCoordinator.bleDevices[i];
      if (!matchesFilter(scanFilterTargetOf(d.connectable, d.advertServiceUuids, d.advertManufacturerHex),
        filter)) {
        continue;
      }
      merged.push({
        deviceKey: bleInventoryKey(d.deviceId),
        kind: InventoryDeviceKind.Ble,
        displayName: d.displayName.length > 0 ? d.displayName : ScanUiLabels.unknownBleDevice,
        detailLine: d.detailLine,
        extraLine: d.advertSummary,
        rssi: d.rssi,
        linkState: d.linkState
      });
    }
    for (let i = 0; i < HomeInventoryCoordinator.lanDevices.length; i++) {
      const d = HomeInventoryCoordinator.lanDevices[i];
      merged.push({
        deviceKey: d.deviceKey,
        kind: InventoryDeviceKind.Lan,
        displayName: d.displayName,
        detailLine: `${d.hostAddress}:${d.port}`,
        extraLine: formatLanExtraLine(d.serviceTypes, d.txtLine),
        rssi: 0,
        linkState: DeviceLinkState.Discovered
      });
    }
    return applyConnectedBadge(merged, HomeInventoryCoordinator.connectedInventoryKeys());
  }

  private static connectedInventoryKeys(): Set<string> {
    const keys: Set<string> = new Set();
    const ids: string[] = GattFacade.connectedDeviceIds();
    for (let i = 0; i < ids.length; i++) {
      keys.add(bleInventoryKey(ids[i]));
    }
    return keys;
  }

  private static recordBleHistory(list: ScannedDevice[]): void {
    const now: number = Date.now();
    for (let i = 0; i < list.length; i++) {
      const d: ScannedDevice = list[i];
      const key: string = bleInventoryKey(d.deviceId);
      AdvertHistory.push(key, now, d.rssi);
      AdvertHistory.recordSnapshot(key, {
        flags: d.advertFlags,
        localName: d.advertLocalName,
        txPower: d.advertTxPower,
        serviceUuids: d.advertServiceUuids.slice(),
        manufacturerHex: d.advertManufacturerHex,
        serviceDataHex: d.advertServiceDataHex
      });
    }
  }

  static start(context: common.Context, onUpdate: InventoryUpdateCallback,
    onComplete?: InventoryCompleteCallback, enableBleScan: boolean = true,
    enableLanScan: boolean = true): boolean {
    const session = HomeInventoryCoordinator.session;
    if (!session || session.isScanning()) {
      return false;
    }
    ScanUiLabels.load(context);
    let mdnsStarted = false;
    let bleStarted = false;
    const request: ScanRequest = {
      start: (dispatch: (write: () => void) => void): boolean => {
        HomeInventoryCoordinator.bleDevices = [];
        HomeInventoryCoordinator.lanDevices = [];
        if (enableLanScan) {
          mdnsStarted = MdnsScanService.start(context, (list: LanDiscoveredDevice[]) => {
            dispatch(() => {
              HomeInventoryCoordinator.lanDevices = list.slice();
            });
          });
        }
        if (enableBleScan) {
          try {
            bleStarted = BleScanCoordinator.start((list: ScannedDevice[]) => {
              dispatch(() => {
                HomeInventoryCoordinator.bleDevices = list.slice();
                HomeInventoryCoordinator.recordBleHistory(list);
              });
            });
          } catch (_err) {
            bleStarted = false;
          }
        }
        return mdnsStarted || bleStarted;
      },
      schedule: (expire: () => void): () => void => {
        const timerId = setTimeout(expire, SCAN_TIMEOUT_MS) as number;
        return () => clearTimeout(timerId);
      },
      stop: () => {
        if (bleStarted) {
          BleScanCoordinator.stop(BLE_SCAN_STOP_QUIET);
        }
        if (mdnsStarted) {
          MdnsScanService.stop();
        }
      }
    };
    return session.start(request, {
      onUpdate: () => onUpdate(HomeInventoryCoordinator.mergeDevices()),
      onComplete: onComplete ?? (() => {})
    });
  }

  static stop(notifyComplete: boolean = true): void {
    HomeInventoryCoordinator.session?.stop(notifyComplete);
  }

  static stopForBackground(): void {
    HomeInventoryCoordinator.stop(true);
  }
}
