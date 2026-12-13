import {
  InventoryViewModel,
  defaultScanFilter,
  ScanFilter,
  InventoryUiPhase,
  scanFilterIsActive,
  isLandscapeLayout,
  HomeInventoryPanel
} from 'nearby';
import { BluetoothHelper } from '../shared/platform/BluetoothHelper';
import { PermissionHelper } from '../shared/platform/PermissionHelper';
import { nextBluetoothPermissionStep } from '../shared/platform/PermissionPurpose';
import { PrivacyConsentHelper } from '../shared/platform/PrivacyConsentHelper';
import { WifiNetworkHelper } from '../shared/platform/WifiNetworkHelper';
import { AppleTheme, WindowLayoutStore } from 'foundation';
import { common } from '@kit.AbilityKit';
import { PromptAction } from '@kit.ArkUI';

@Component
export struct HomeInventory {
  paths: NavPathStack = new NavPathStack();
  @Prop @Watch('visibilityChanged') active: boolean = true;

  private visibilityChanged(): void {
    if (this.active) {
      this.resumeInventory();
    } else {
      this.pauseInventory();
    }
  }
  @State private model: InventoryViewModel = new InventoryViewModel();
  @State radarActive: boolean = true;
  @State wifiSsid: string = '';
  @State filterUuid: string = '';
  @State filterMfg: string = '';
  @State filterConnectableOnly: boolean = false;
  @State scanFilterPopupVisible: boolean = false;
  @State pageAreaWidth: number = 0;
  @State pageAreaHeight: number = 0;
  @State pageLandscape: boolean = false;
  @StorageLink(WindowLayoutStore.WIDTH_KEY) @Watch('onWindowMetricsChanged') mainWindowWidth: number = 0;
  @StorageLink(WindowLayoutStore.HEIGHT_KEY) @Watch('onWindowMetricsChanged') mainWindowHeight: number = 0;
  private actionInFlight: boolean = false;
  private pageAlive: boolean = true;
  private bluetoothAskAttempted: boolean = false;

  private abilityContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private prompt(): PromptAction {
    return this.getUIContext().getPromptAction();
  }

  private mainWindowHeightVp(): number {
    if (this.mainWindowHeight <= 0) {
      return this.pageAreaHeight;
    }
    return this.getUIContext().px2vp(this.mainWindowHeight);
  }

  aboutToAppear(): void {
    this.pageAlive = true;
    this.radarActive = true;
    this.restoreScanFilterFields();
    this.syncPageOrientation(this.pageAreaWidth, this.pageAreaHeight);
    this.refreshWifiSsid();
  }

  aboutToDisappear(): void {
    this.pageAlive = false;
    this.model.stop();
  }

  private pauseInventory(): void {
    this.radarActive = false;
    this.model.stop();
  }

  private resumeInventory(): void {
    this.radarActive = true;
    this.refreshWifiSsid();
    this.model.refresh();
  }

  private restoreScanFilterFields(): void {
    const filter: ScanFilter = this.model.initialize(this.abilityContext());
    this.filterUuid = filter.serviceUuid !== undefined ? filter.serviceUuid : '';
    this.filterMfg = filter.manufacturerId !== undefined ? filter.manufacturerId : '';
    this.filterConnectableOnly = filter.connectableOnly;
  }

  private applyScanFilter(): void {
    const next: ScanFilter = {
      serviceUuid: this.filterUuid,
      manufacturerId: this.filterMfg,
      connectableOnly: this.filterConnectableOnly
    };
    this.model.applyFilter(next);
  }

  private currentScanFilter(): ScanFilter {
    return {
      serviceUuid: this.filterUuid,
      manufacturerId: this.filterMfg,
      connectableOnly: this.filterConnectableOnly
    };
  }

  private scanFilterActive(): boolean {
    return scanFilterIsActive(this.currentScanFilter());
  }

  private toggleScanFilterPopup(): void {
    this.scanFilterPopupVisible = !this.scanFilterPopupVisible;
  }

  private onScanFilterPopupStateChange(isVisible: boolean): void {
    this.scanFilterPopupVisible = isVisible;
  }

  private clearScanFilter(): void {
    const reset: ScanFilter = defaultScanFilter();
    this.filterUuid = reset.serviceUuid !== undefined ? reset.serviceUuid : '';
    this.filterMfg = reset.manufacturerId !== undefined ? reset.manufacturerId : '';
    this.filterConnectableOnly = reset.connectableOnly;
    this.applyScanFilter();
  }

  private async refreshWifiSsid(): Promise<void> {
    this.wifiSsid = await WifiNetworkHelper.linkedSsid();
  }

  private async ensureBluetoothPermission(context: common.UIAbilityContext): Promise<boolean> {
    if (await PermissionHelper.hasBluetoothPermission(context)) {
      return true;
    }
    const ask = await PermissionHelper.requestBluetoothPermission(context);
    if (ask.granted) {
      return true;
    }
    const step = nextBluetoothPermissionStep(ask.granted, ask.dialogShown, this.bluetoothAskAttempted);
    this.bluetoothAskAttempted = true;
    if (step === 'wait') {
      this.prompt().showToast({ message: $r('app.string.toast_bluetooth_permission') });
      return false;
    }
    const goSetting = await this.prompt().showDialog({
      title: $r('app.string.dialog_bluetooth_denied_title'),
      message: $r('app.string.dialog_bluetooth_denied_message'),
      buttons: [
        { text: $r('app.string.dialog_btn_cancel'), color: AppleTheme.INK_MUTED },
        { text: $r('app.string.dialog_btn_go_settings'), color: AppleTheme.PRIMARY }
      ]
    });
    if (goSetting.index !== 1) {
      return false;
    }
    const granted = await PermissionHelper.requestBluetoothPermissionFromSetting(context);
    if (!granted) {
      this.prompt().showToast({ message: $r('app.string.toast_bluetooth_permission_denied') });
    }
    return granted;
  }

  private async startInventoryScan(): Promise<void> {
    if (this.actionInFlight || this.model.phase === InventoryUiPhase.Scanning) {
      return;
    }
    this.actionInFlight = true;
    try {
      const context = this.abilityContext();
      const accepted = await PrivacyConsentHelper.isPrivacyAccepted(context);
      if (!this.pageAlive || !this.active) {
        return;
      }
      if (!accepted) {
        this.prompt().showToast({ message: $r('app.string.toast_privacy_required') });
        this.paths.pop();
        return;
      }

      const useMockBle = this.model.isDemo();
      const btGranted = await this.ensureBluetoothPermission(context);
      if (!this.pageAlive || !this.active) {
        return;
      }

      let enableBleScan = btGranted;
      try {
        if (btGranted && !useMockBle && !BluetoothHelper.isEnabled()) {
          this.prompt().showToast({ message: $r('app.string.toast_bluetooth_off') });
          enableBleScan = false;
        }
      } catch (_) {
        this.prompt().showToast({ message: $r('app.string.toast_action_failed') });
        enableBleScan = false;
      }

      await this.refreshWifiSsid();
      if (!this.pageAlive || !this.active) {
        return;
      }
      let enableLanScan = useMockBle;
      try {
        enableLanScan = useMockBle || WifiNetworkHelper.isWifiLinked();
      } catch (_) {
        this.prompt().showToast({ message: $r('app.string.toast_action_failed') });
      }
      if (!enableLanScan && !useMockBle && enableBleScan) {
        this.prompt().showToast({ message: $r('app.string.toast_wifi_only_ble') });
      }

      if (!enableBleScan && !enableLanScan) {
        return;
      }

      if (!this.pageAlive || !this.active) {
        return;
      }

      if (useMockBle) {
        this.prompt().showToast({ message: $r('app.string.toast_mock_demo') });
      }
      const started = this.model.start(context, enableBleScan, enableLanScan);
      if (!started) {
        this.prompt().showToast({ message: $r('app.string.toast_scan_start_failed') });
      }
    } catch (_err) {
      this.prompt().showToast({ message: $r('app.string.toast_action_failed') });
    } finally {
      this.actionInFlight = false;
    }
  }

  private stopScan(): void {
    this.model.stop();
  }

  private syncPageAreaFromChange(width: number, height: number): void {
    if (width > 0 && height > 0) {
      this.pageAreaWidth = width;
      this.pageAreaHeight = height;
      this.syncPageOrientation(width, height);
    }
  }

  onWindowMetricsChanged(): void {
    if (this.mainWindowWidth > 0 && this.mainWindowHeight > 0) {
      this.applyPageLandscape(this.mainWindowWidth, this.mainWindowHeight);
    } else {
      this.applyPageLandscape(this.pageAreaWidth, this.pageAreaHeight);
    }
  }

  private applyPageLandscape(width: number, height: number): void {
    if (width > 0 && height > 0) {
      this.pageLandscape = isLandscapeLayout(width, height);
    }
  }

  private openDeviceWorkbench(deviceKey: string): void {
    if (deviceKey.length === 0) {
      return;
    }
    this.paths.pushPathByName('workbench', deviceKey);
  }

  private syncPageOrientation(areaWidth: number, areaHeight: number): void {
    let width = areaWidth;
    let height = areaHeight;
    if (width <= 0 || height <= 0) {
      width = this.mainWindowWidth;
      height = this.mainWindowHeight;
    }
    this.applyPageLandscape(width, height);
  }

  @Builder
  pageHeader() {
    Row() {
      Button({ type: ButtonType.Circle, stateEffect: true }) {
        Text('‹')
          .fontSize(22)
          .fontColor(AppleTheme.PRIMARY)
      }
      .width(40)
      .height(40)
      .backgroundColor(AppleTheme.CANVAS)
      .border({ width: 1, color: AppleTheme.HAIRLINE })
      .accessibilityText($r('app.string.a11y_back'))
      .onClick(() => {
        this.paths.pop();
      })
      Blank()
        .layoutWeight(1)
      Text($r('app.string.inventory_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppleTheme.INK)
      Blank()
        .layoutWeight(1)
      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 6 }) {
          Text($r('app.string.inventory_filter_title'))
            .fontSize(AppleTheme.FONT_BODY)
            .fontColor(this.scanFilterActive() ? AppleTheme.PRIMARY : AppleTheme.INK)
          if (this.scanFilterActive()) {
            Text('•')
              .fontSize(18)
              .fontColor(AppleTheme.PRIMARY)
              .accessibilityText($r('app.string.inventory_filter_active_badge'))
          }
        }
      }
      .height(40)
      .padding({ left: 12, right: 12 })
      .backgroundColor(AppleTheme.CANVAS)
      .border({ width: 1, color: this.scanFilterActive() ? AppleTheme.PRIMARY : AppleTheme.HAIRLINE })
      .borderRadius(AppleTheme.RADIUS_PILL)
      .accessibilityText($r('app.string.inventory_a11y_filter_toggle'))
      .bindPopup(this.scanFilterPopupVisible, {
        builder: this.scanFilterPopup,
        placement: Placement.Bottom,
        enableArrow: true,
        showInSubWindow: true,
        mask: { color: '#33000000' },
        onStateChange: (event) => {
          this.onScanFilterPopupStateChange(event.isVisible);
        }
      })
      .onClick(() => {
        this.toggleScanFilterPopup();
      })
    }
    .width('100%')
    .padding({ bottom: 4 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  scanFilterPopup() {
    Column({ space: 10 }) {
      Row() {
        Text($r('app.string.inventory_filter_title'))
          .fontSize(AppleTheme.FONT_BODY)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppleTheme.INK)
          .layoutWeight(1)
        if (this.scanFilterActive()) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Row() {
              SymbolGlyph($r('sys.symbol.eraser_line'))
                .fontSize(18)
                .fontWeight(FontWeight.Regular)
                .fontColor([AppleTheme.INK_MUTED])
                .accessibilityLevel('no')
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width(32)
          .height(32)
          .padding(0)
          .backgroundColor(AppleTheme.CANVAS)
          .border({ width: 1, color: AppleTheme.HAIRLINE })
          .accessibilityText($r('app.string.inventory_a11y_filter_clear'))
          .onClick(() => {
            this.clearScanFilter();
          })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      TextInput({ placeholder: $r('app.string.inventory_filter_uuid'), text: this.filterUuid })
        .width('100%')
        .height(36)
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK)
        .placeholderColor(AppleTheme.INK_MUTED)
        .backgroundColor(AppleTheme.CANVAS)
        .border({ width: 1, color: AppleTheme.HAIRLINE })
        .borderRadius(AppleTheme.RADIUS_LG)
        .padding({ left: 10, right: 10 })
        .accessibilityText($r('app.string.inventory_a11y_filter_uuid'))
        .onChange((value: string) => {
          this.filterUuid = value;
          this.applyScanFilter();
        })
      TextInput({ placeholder: $r('app.string.inventory_filter_mfg'), text: this.filterMfg })
        .width('100%')
        .height(36)
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK)
        .placeholderColor(AppleTheme.INK_MUTED)
        .backgroundColor(AppleTheme.CANVAS)
        .border({ width: 1, color: AppleTheme.HAIRLINE })
        .borderRadius(AppleTheme.RADIUS_LG)
        .padding({ left: 10, right: 10 })
        .accessibilityText($r('app.string.inventory_a11y_filter_mfg'))
        .onChange((value: string) => {
          this.filterMfg = value;
          this.applyScanFilter();
        })
      Row({ space: 8 }) {
        Toggle({ type: ToggleType.Switch, isOn: this.filterConnectableOnly })
          .selectedColor(AppleTheme.PRIMARY)
          .accessibilityText($r('app.string.inventory_a11y_filter_connectable'))
          .onChange((isOn: boolean) => {
            this.filterConnectableOnly = isOn;
            this.applyScanFilter();
          })
        Text($r('app.string.inventory_filter_connectable'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
          .layoutWeight(1)
      }
      .width('100%')
      .height(AppleTheme.TOUCH_TARGET_VP)
      .alignItems(VerticalAlign.Center)
    }
    .width(300)
    .padding(14)
    .backgroundColor(AppleTheme.CANVAS)
    .borderRadius(AppleTheme.RADIUS_LG)
    .border({ width: 1, color: AppleTheme.HAIRLINE })
  }

  @Builder
  scanStopButton() {
    Button($r('app.string.btn_stop_scan'))
      .fontSize(AppleTheme.FONT_BODY)
      .fontColor(AppleTheme.PRIMARY)
      .backgroundColor(AppleTheme.CANVAS)
      .border({ width: 1, color: AppleTheme.PRIMARY })
      .borderRadius(AppleTheme.RADIUS_PILL)
      .accessibilityText($r('app.string.a11y_stop_scan'))
      .onClick(() => this.stopScan())
  }

  @Builder
  rescanButton() {
    Button($r('app.string.btn_start_scan'))
      .fontSize(AppleTheme.FONT_BODY)
      .fontColor(AppleTheme.CANVAS)
      .backgroundColor(AppleTheme.PRIMARY)
      .borderRadius(AppleTheme.RADIUS_PILL)
      .accessibilityText($r('app.string.a11y_rescan'))
      .onClick(() => {
        this.startInventoryScan().catch(() => {
          this.prompt().showToast({ message: $r('app.string.toast_action_failed') });
        });
      })
  }

  @Builder
  landscapeScanStopButton() {
    Button($r('app.string.btn_stop_scan'))
      .fontSize(AppleTheme.FONT_BODY)
      .fontColor(AppleTheme.PRIMARY)
      .backgroundColor(AppleTheme.CANVAS)
      .border({ width: 1, color: AppleTheme.PRIMARY })
      .borderRadius(AppleTheme.RADIUS_PILL)
      .width('100%')
      .accessibilityText($r('app.string.a11y_stop_scan'))
      .onClick(() => this.stopScan())
  }

  @Builder
  landscapeRescanButton() {
    Button($r('app.string.btn_start_scan'))
      .fontSize(AppleTheme.FONT_BODY)
      .fontColor(AppleTheme.CANVAS)
      .backgroundColor(AppleTheme.PRIMARY)
      .borderRadius(AppleTheme.RADIUS_PILL)
      .width('100%')
      .accessibilityText($r('app.string.a11y_rescan'))
      .onClick(() => {
        this.startInventoryScan().catch(() => {
          this.prompt().showToast({ message: $r('app.string.toast_action_failed') });
        });
      })
  }

  @LocalBuilder
  landscapeScanAction() {
    if (this.model.phase === InventoryUiPhase.Scanning) {
      this.landscapeScanStopButton()
    } else {
      this.landscapeRescanButton()
    }
  }

  build() {
    Column({ space: 12 }) {
      this.pageHeader()
      HomeInventoryPanel({
        devices: this.model.devices,
        active: this.radarActive,
        scanning: this.model.phase === InventoryUiPhase.Scanning,
        isLandscapeLayout: this.pageLandscape,
        windowHeightVp: this.mainWindowHeightVp(),
        wifiSsid: this.wifiSsid,
        landscapeScanAction: this.landscapeScanAction,
        onOpenWorkbench: (deviceKey: string): void => {
          this.openDeviceWorkbench(deviceKey);
        }
      })
        .layoutWeight(1)
        .width('100%')

      if (!this.pageLandscape) {
        if (this.model.phase === InventoryUiPhase.Scanning) {
          this.scanStopButton()
        } else {
          this.rescanButton()
        }
      }
    }
    .padding(this.pageLandscape
      ? { left: 16, right: 16, top: 12, bottom: 12 }
      : { left: 24, right: 24, top: 16, bottom: 24 })
    .width('100%')
    .height('100%')
    .backgroundColor(AppleTheme.CANVAS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAreaChange((_old, area) => {
      this.syncPageAreaFromChange(area.width as number, area.height as number);
    })
  }

}
