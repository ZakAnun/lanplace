import { selectionKeyIfStillPresent } from '../domain/InventoryDeviceMerge';
import { HomeInventoryDevice, InventoryDeviceKind } from '../domain/HomeInventoryDevice';
import { computeDevicePickerListMaxHeightVp } from '../../../shared/layout/DevicePickerSheetLayout';
import { computeRadarCanvasSize, LANDSCAPE_RIGHT_RAIL_WIDTH, radarZoneWidth } from '../../../shared/layout/RadarLayoutHelper';
import { DeviceLinkState } from 'connectivity';
import { HomeInventoryDeviceInfoBar } from './HomeInventoryDeviceInfoBar';
import { InventoryDiscoveryRadar } from './InventoryDiscoveryRadar';
import { InventoryDevicePickerSheet } from './InventoryDevicePickerSheet';
import { AppleTheme } from 'foundation';

@Component
export struct HomeInventoryPanel {
  @Prop @Watch('onDevicesChanged') devices: HomeInventoryDevice[] = [];
  @Prop @Watch('onLayoutModeChanged') isLandscapeLayout: boolean = false;
  @Prop scanning: boolean = false;
  @Prop @Watch('onActiveChanged') active: boolean = true;
  @Prop windowHeightVp: number = 0;
  @Prop wifiSsid: string = '';
  @State selectedDeviceKey: string = '';
  @State layoutWidth: number = 0;
  @State layoutHeight: number = 0;
  @State radarCanvasSize: number = 280;
  @State showDevicePickerSheet: boolean = false;
  @BuilderParam landscapeScanAction: () => void = this.emptySlot;
  onOpenWorkbench: (deviceKey: string) => void = (_deviceKey: string): void => {
  };

  @Builder
  emptySlot() {
  }

  onLayoutModeChanged(): void {
    this.refreshRadarSize();
  }

  onDevicesChanged(): void {
    if (this.devices.length === 0) {
      this.showDevicePickerSheet = false;
    }
    this.syncSelection();
  }

  onActiveChanged(): void {
    if (!this.active) {
      this.showDevicePickerSheet = false;
    }
  }

  private devicePickerListMaxHeight(): number {
    const windowVp = this.windowHeightVp > 0 ? this.windowHeightVp : this.layoutHeight;
    return computeDevicePickerListMaxHeightVp(windowVp);
  }

  aboutToAppear(): void {
    this.syncSelection();
  }

  private syncSelection(): void {
    this.selectedDeviceKey = selectionKeyIfStillPresent(this.selectedDeviceKey, this.devices);
  }

  private openSelectedWorkbench(): void {
    if (this.selectedDeviceKey.length === 0) {
      return;
    }
    this.onOpenWorkbench(this.selectedDeviceKey);
  }

  private selectedDevice(): HomeInventoryDevice {
    const devices: HomeInventoryDevice[] = this.devices;
    const selectedKey: string = this.selectedDeviceKey;
    for (let i = 0; i < devices.length; i++) {
      if (devices[i].deviceKey === selectedKey) {
        return devices[i];
      }
    }
    return {
      deviceKey: '',
      kind: InventoryDeviceKind.Ble,
      displayName: '',
      detailLine: '',
      extraLine: '',
      rssi: 0,
      linkState: DeviceLinkState.Discovered
    };
  }

  private refreshRadarSize(): void {
    if (this.layoutWidth <= 0 || this.layoutHeight <= 0) {
      return;
    }
    const zoneW = radarZoneWidth(this.layoutWidth, this.isLandscapeLayout);
    const showPicker = this.isLandscapeLayout ? false : this.devices.length > 0;
    this.radarCanvasSize = computeRadarCanvasSize(zoneW, this.layoutHeight, this.isLandscapeLayout, showPicker);
  }

  @Builder
  wifiBanner() {
    if (this.wifiSsid.length > 0) {
      Text($r('app.string.nearby_inventory_wifi_ssid', this.wifiSsid))
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK_MUTED)
        .width('100%')
        .textAlign(TextAlign.Center)
    }
  }

  @Builder
  hintText() {
    if (this.devices.length > 0) {
      Text($r('app.string.nearby_inventory_device_count', this.devices.length))
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK_MUTED)
        .width('100%')
        .textAlign(TextAlign.Center)
    } else if (this.scanning) {
      Text($r('app.string.nearby_inventory_scanning_hint'))
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK_MUTED)
        .width('100%')
        .textAlign(TextAlign.Center)
    } else {
      Text($r('app.string.nearby_inventory_empty'))
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK_MUTED)
        .width('100%')
        .textAlign(TextAlign.Center)
    }
  }

  @Builder
  legendRow() {
    Row({ space: 16 }) {
      Row({ space: 6 }) {
        Row().width(8).height(8).borderRadius(AppleTheme.RADIUS_PILL).backgroundColor(AppleTheme.PRIMARY)
        Text($r('app.string.nearby_inventory_legend_ble'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
      }
      Row({ space: 6 }) {
        Row().width(8).height(8).borderRadius(AppleTheme.RADIUS_PILL).backgroundColor(AppleTheme.LAN_ACCENT)
        Text($r('app.string.nearby_inventory_legend_lan'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
      }
    }
    .justifyContent(FlexAlign.Center)
    .width('100%')
  }

  @Builder
  radarBlock() {
    Stack({ alignContent: Alignment.Center }) {
      InventoryDiscoveryRadar({
        active: this.active,
        devices: this.devices,
        selectedDeviceKey: $selectedDeviceKey,
        canvasSize: this.radarCanvasSize
      })
    }
    .width('100%')
    .height(this.radarCanvasSize)
    .alignContent(Alignment.Center)
  }

  @Builder
  textDevicePickerEntry() {
    if (this.devices.length > 0) {
      Button($r('app.string.nearby_inventory_picker_show'))
        .type(ButtonType.Normal)
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.PRIMARY)
        .backgroundColor(Color.Transparent)
        .borderRadius(AppleTheme.RADIUS_PILL)
        .height(AppleTheme.TOUCH_TARGET_VP)
        .width('100%')
        .accessibilityText($r('app.string.nearby_inventory_a11y_picker_show'))
        .onClick(() => {
          this.showDevicePickerSheet = true;
        })
    }
  }

  private closeDevicePickerSheet(): void {
    this.showDevicePickerSheet = false;
  }

  private onDevicePickerSheetDisappear(): void {
    this.closeDevicePickerSheet();
  }

  private devicePickerSheetOptions(): SheetOptions {
    const options: SheetOptions = {
      height: SheetSize.FIT_CONTENT,
      dragBar: true,
      showClose: false,
      preferType: SheetType.BOTTOM,
      maskColor: AppleTheme.SHEET_MASK,
      onDisappear: (): void => {
        this.onDevicePickerSheetDisappear();
      }
    };
    return options;
  }

  @Builder
  devicePickerSheetPanel() {
    InventoryDevicePickerSheet({
      devices: this.devices,
      listMaxHeight: this.devicePickerListMaxHeight(),
      selectedDeviceKey: $selectedDeviceKey,
      onPick: (deviceKey: string): void => {
        this.selectedDeviceKey = deviceKey;
        this.closeDevicePickerSheet();
        this.onOpenWorkbench(deviceKey);
      },
      onClose: (): void => {
        this.closeDevicePickerSheet();
      }
    })
  }

  @Builder
  landscapeCenter() {
    Column() {
      this.radarBlock()
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .clip(true)
  }

  @Builder
  landscapeRailStatus() {
    Column({ space: 2 }) {
      Row({ space: 4 }) {
        Text($r('app.string.nearby_inventory_legend_ble'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
        Text('·')
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
        Text($r('app.string.nearby_inventory_legend_lan'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      if (this.wifiSsid.length > 0) {
        Text($r('app.string.nearby_inventory_wifi_ssid', this.wifiSsid))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      } else if (this.devices.length > 0) {
        Text($r('app.string.nearby_inventory_device_count', this.devices.length))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      } else if (this.scanning) {
        Text($r('app.string.nearby_inventory_scanning_hint'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      } else {
        Text($r('app.string.nearby_inventory_empty'))
          .fontSize(AppleTheme.FONT_CAPTION)
          .fontColor(AppleTheme.INK_MUTED)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  landscapeRightRail() {
    Column({ space: 8 }) {
      this.landscapeScanAction()
      this.textDevicePickerEntry()
      this.landscapeRailStatus()
      Column() {
        Scroll() {
          HomeInventoryDeviceInfoBar({
            device: this.selectedDevice(),
            emptyStateHorizontalPadding: 0,
            onOpen: (): void => {
              this.openSelectedWorkbench();
            }
          })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width(LANDSCAPE_RIGHT_RAIL_WIDTH)
    .height('100%')
    .padding(8)
    .backgroundColor(AppleTheme.CANVAS)
    .clip(true)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  radarStage() {
    Column({ space: 8 }) {
      this.wifiBanner()
      Text($r('app.string.nearby_inventory_scope_hint'))
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK_MUTED)
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .width('100%')
      this.hintText()
      this.legendRow()
      Column() {
        this.radarBlock()
      }
      .layoutWeight(1)
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      this.textDevicePickerEntry()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  portraitBody() {
    Column({ space: 12 }) {
      Column() {
        this.radarStage()
      }
      .layoutWeight(1)
      .width('100%')
      .alignItems(HorizontalAlign.Center)

      HomeInventoryDeviceInfoBar({
        device: this.selectedDevice(),
        onOpen: (): void => {
          this.openSelectedWorkbench();
        }
      })
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  landscapeBody() {
    Row({ space: 12 }) {
      Column() {
        this.landscapeCenter()
      }
      .layoutWeight(1)
      .height('100%')
      .alignItems(HorizontalAlign.Center)

      this.landscapeRightRail()
    }
    .width('100%')
    .height('100%')
    .alignItems(VerticalAlign.Top)
  }

  build() {
    Column() {
      if (this.isLandscapeLayout) {
        this.landscapeBody()
      } else {
        this.portraitBody()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_old, area) => {
      const w = area.width as number;
      const h = area.height as number;
      if (w > 0 && h > 0) {
        this.layoutWidth = w;
        this.layoutHeight = h;
        this.refreshRadarSize();
      }
    })
    .bindSheet(this.showDevicePickerSheet, this.devicePickerSheetPanel(), this.devicePickerSheetOptions())
  }
}
