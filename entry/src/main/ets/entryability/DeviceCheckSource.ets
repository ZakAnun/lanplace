import {
  ScannedDevice,
  ScanUiLabels,
  BleScanService,
  BLE_SCAN_STOP_QUIET,
  LanDiscoveredDevice,
  MdnsScanService
} from 'connectivity';
import { BluetoothHelper } from '../shared/platform/BluetoothHelper';
import { PermissionHelper } from '../shared/platform/PermissionHelper';
import { WifiNetworkHelper } from '../shared/platform/WifiNetworkHelper';
import { common } from '@kit.AbilityKit';
import { CheckSource } from 'diagnostics';

export class DeviceCheckSource implements CheckSource {
  private context: common.UIAbilityContext;
  private static owner: DeviceCheckSource | undefined = undefined;
  private channel: string = '';

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  static stopForBackground(): void {
    DeviceCheckSource.owner?.stop();
  }

  async prepare(kind: string): Promise<string> {
    if (kind === 'ipp') {
      return WifiNetworkHelper.isWifiLinked() ? '' : this.context.resourceManager.getStringSync($r('app.string.tools_no_wifi').id);
    }
    if (!await PermissionHelper.hasBluetoothPermission(this.context)) {
      const result = await PermissionHelper.requestBluetoothPermission(this.context);
      if (!result.granted) {
        return this.context.resourceManager.getStringSync($r('app.string.tools_denied').id);
      }
    }
    ScanUiLabels.load(this.context);
    return BluetoothHelper.isEnabled() ? '' : this.context.resourceManager.getStringSync($r('app.string.tools_off').id);
  }

  start(kind: string, devices: (list: ScannedDevice[]) => void, ipp: (count: number) => void,
    sample: (id: string, rssi: number) => void, failed: () => void): boolean {
    if (DeviceCheckSource.owner || MdnsScanService.isScanning() || BleScanService.isScanning()) {
      return false;
    }
    const started = kind === 'ipp' ?
      MdnsScanService.start(this.context, (list: LanDiscoveredDevice[]) => ipp(list.length), true, failed) :
      BleScanService.start(devices, undefined, sample);
    if (started) {
      this.channel = kind;
      DeviceCheckSource.owner = this;
    }
    return started;
  }

  stop(): void {
    if (DeviceCheckSource.owner !== this) {
      return;
    }
    DeviceCheckSource.owner = undefined;
    if (this.channel === 'ipp') {
      MdnsScanService.stop();
    } else {
      BleScanService.stop(BLE_SCAN_STOP_QUIET);
    }
  }
}
