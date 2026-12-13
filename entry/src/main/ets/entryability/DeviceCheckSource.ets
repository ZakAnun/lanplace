import { CheckKind, CheckState } from 'foundation';
import {
  ScanSession,
  ScanOwner,
  ScanRequest,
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
  private static session?: ScanSession;
  private owner?: ScanOwner;

  static installSession(session: ScanSession): void {
    DeviceCheckSource.session = session;
  }

  constructor(context: common.UIAbilityContext) {
    this.context = context;
    const session = DeviceCheckSource.session;
    if (session) {
      this.owner = new ScanOwner(session);
    }
  }

  async prepare(kind: string): Promise<CheckState> {
    try {
      if (kind === CheckKind.Printer) {
        return WifiNetworkHelper.isWifiLinked() ? CheckState.Passed : CheckState.Disabled;
      }
      if (!await PermissionHelper.hasBluetoothPermission(this.context)) {
        const result = await PermissionHelper.requestBluetoothPermission(this.context);
        if (!result.granted) {
          return CheckState.Denied;
        }
      }
      ScanUiLabels.load(this.context);
      return BluetoothHelper.isEnabled() ? CheckState.Passed : CheckState.Disabled;
    } catch (_) {
      return CheckState.Unknown;
    }
  }

  start(kind: string, devices: (list: ScannedDevice[]) => void, ipp: (count: number) => void,
    sample: (id: string, rssi: number) => void, failed: () => void): boolean {
    const owner = this.owner;
    if (!owner) {
      return false;
    }
    const printer = kind === CheckKind.Printer;
    const request: ScanRequest = {
      start: (dispatch: (write: () => void) => void): boolean => {
        if (printer) {
          return MdnsScanService.start(this.context, (list: LanDiscoveredDevice[]) => {
            dispatch(() => ipp(list.length));
          }, true, () => dispatch(failed));
        }
        return BleScanService.start((list: ScannedDevice[]) => dispatch(() => devices(list)),
          undefined, (id: string, rssi: number) => dispatch(() => sample(id, rssi)));
      },
      // RunCheck owns the measurement window and stops this handle on finish.
      schedule: (): () => void => () => {},
      stop: () => {
        if (printer) {
          MdnsScanService.stop();
        } else {
          BleScanService.stop(BLE_SCAN_STOP_QUIET);
        }
      }
    };
    return owner.start(request, { onUpdate: () => {}, onComplete: failed });
  }

  stop(): void {
    this.owner?.stop(false);
  }
}
