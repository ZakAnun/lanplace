import { mergeScanResult } from '../../../shared/ble/BleAdvertParser';
import { ScannedDevice } from '../../../shared/ble/ScannedDevice';
import { SCAN_TIMEOUT_MS } from '../../../shared/platform/Constants';
import { BleScanStopOptions, BLE_SCAN_STOP_QUIET, BLE_SCAN_STOP_WITH_COMPLETE } from './BleScanStopOptions';
import { ble } from '@kit.ConnectivityKit';
import { BusinessError } from '@kit.BasicServicesKit';

export { BleScanStopOptions, BLE_SCAN_STOP_QUIET, BLE_SCAN_STOP_WITH_COMPLETE };

type ScanCallback = (devices: ScannedDevice[]) => void;
type ScanCompleteCallback = () => void;

export class BleScanService {
  private static generation: number = 0;
  private static scanning: boolean = false;
  private static deviceMap: Map<string, ScannedDevice> = new Map();
  private static timerId: number = -1;
  private static throttleId: number = -1;
  private static onUpdate: ScanCallback = () => {};
  private static onComplete: ScanCompleteCallback = () => {};

  private static emitUpdate(): void {
    const list = Array.from(BleScanService.deviceMap.values());
    list.sort((a, b) => b.rssi - a.rssi);
    BleScanService.onUpdate(list);
  }

  private static detachListener(): void {
    try {
      ble.off('BLEDeviceFind', BleScanService.onDeviceFind);
    } catch (_err) {
      // ignore
    }
  }

  private static onDeviceFind: (results: Array<ble.ScanResult>) => void = () => {};

  private static mergeResults(results: Array<ble.ScanResult>, generation: number): void {
    for (const item of results) {
      const merged = mergeScanResult(
        item.deviceId,
        item.deviceName ?? '',
        item.rssi,
        item.connectable,
        item.data
      );
      BleScanService.deviceMap.set(item.deviceId, merged);
    }
    if (BleScanService.throttleId >= 0) {
      return;
    }
    BleScanService.throttleId = setTimeout(() => {
      if (!BleScanService.scanning || generation !== BleScanService.generation) {
        return;
      }
      BleScanService.throttleId = -1;
      BleScanService.emitUpdate();
    }, 400) as number;
  }

  static isScanning(): boolean {
    return BleScanService.scanning;
  }

  static start(onUpdate: ScanCallback, onComplete?: ScanCompleteCallback,
    onSample?: (id: string, rssi: number) => void): boolean {
    if (BleScanService.scanning) {
      return false;
    }
    BleScanService.onUpdate = onUpdate;
    BleScanService.onComplete = onComplete ?? (() => {});
    BleScanService.deviceMap.clear();
    BleScanService.scanning = true;
    const generation = ++BleScanService.generation;
    BleScanService.onDeviceFind = (results: Array<ble.ScanResult>) => {
      if (!BleScanService.scanning || generation !== BleScanService.generation) {
        return;
      }
      if (onSample) {
        for (const item of results) {
          onSample(item.deviceId, item.rssi);
        }
      }
      BleScanService.mergeResults(results, generation);
    };
    try {
      ble.on('BLEDeviceFind', BleScanService.onDeviceFind);
      const options: ble.ScanOptions = {
        interval: 0,
        dutyMode: ble.ScanDuty.SCAN_MODE_LOW_LATENCY
      };
      ble.startBLEScan(null, options);
      BleScanService.timerId = setTimeout(() => {
        if (BleScanService.scanning && generation === BleScanService.generation) {
          BleScanService.stop({ emitUpdate: true, notifyComplete: true });
        }
      }, SCAN_TIMEOUT_MS) as number;
      return true;
    } catch (err) {
      BleScanService.scanning = false;
      BleScanService.detachListener();
      BleScanService.onUpdate = () => {};
      BleScanService.onComplete = () => {};
      const e = err as BusinessError;
      throw new Error(`BLE scan failed: ${e.code} ${e.message}`);
    }
  }

  static stop(options?: BleScanStopOptions): void {
    if (!BleScanService.scanning) {
      return;
    }
    const emitUpdate = options?.emitUpdate !== false;
    const notifyComplete = options?.notifyComplete !== false;

    BleScanService.scanning = false;
    if (BleScanService.timerId >= 0) {
      clearTimeout(BleScanService.timerId);
      BleScanService.timerId = -1;
    }
    if (BleScanService.throttleId >= 0) {
      clearTimeout(BleScanService.throttleId);
      BleScanService.throttleId = -1;
    }
    try {
      ble.stopBLEScan();
    } catch (_err) {
      // ignore
    }
    BleScanService.detachListener();

    const updateCb = BleScanService.onUpdate;
    const completeCb = BleScanService.onComplete;
    BleScanService.onUpdate = () => {};
    BleScanService.onComplete = () => {};

    if (emitUpdate) {
      const list = Array.from(BleScanService.deviceMap.values());
      list.sort((a, b) => b.rssi - a.rssi);
      updateCb(list);
    }
    if (notifyComplete) {
      completeCb();
    }
  }
}
