import { DeviceTools, ToolRoute, ToolView } from './DeviceTools';
import { HomeInventory } from './HomeInventory';
import { DeviceWorkbench } from './DeviceWorkbench';
import { privacyPolicyUrlForLanguage } from '../shared/platform/Constants';
import { PrivacyConsentHelper } from '../shared/platform/PrivacyConsentHelper';
import {
  InventoryViewModel,
  InventoryCoordinatorRepository,
  BleDiscoveryRadar,
  computeRadarCanvasSize,
  isLandscapeLayout,
  LANDSCAPE_RIGHT_RAIL_WIDTH,
  radarZoneWidth
} from 'nearby';
import { PrivacyConsentDialog } from '../features/discovery/presentation/PrivacyConsentDialog';
import { AppleTheme, WindowLayoutStore } from 'foundation';
import { common, Want } from '@kit.AbilityKit';
import { PromptAction } from '@kit.ArkUI';

@Entry
@Component
struct Home {
  @State foreground: boolean = true;
  private workbenchModel: InventoryViewModel = new InventoryViewModel();
  private paths: NavPathStack = new NavPathStack();
  @State inventoryVisible: boolean = false;
  @State radarActive: boolean = true;
  @State idleRadarSelectionId: string = '';
  @State idleRadarCanvasSize: number = 280;
  @State pageAreaWidth: number = 0;
  @State pageAreaHeight: number = 0;
  @State pageLandscape: boolean = false;
  private landscapeRadarColumnWidth: number = 0;
  private landscapeRadarColumnHeight: number = 0;
  @StorageLink(WindowLayoutStore.WIDTH_KEY) @Watch('onWindowMetricsChanged') mainWindowWidth: number = 0;
  @StorageLink(WindowLayoutStore.HEIGHT_KEY) @Watch('onWindowMetricsChanged') mainWindowHeight: number = 0;
  private privacyDialogController: CustomDialogController | null = null;
  private actionInFlight: boolean = false;

  private abilityContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private prompt(): PromptAction {
    return this.getUIContext().getPromptAction();
  }

  aboutToAppear(): void {
    const context = this.abilityContext();
    this.workbenchModel.configure(new InventoryCoordinatorRepository(context));
    this.privacyDialogController = new CustomDialogController({
      builder: PrivacyConsentDialog({
        onAgree: () => {
          this.privacyDialogController?.close();
          PrivacyConsentHelper.setPrivacyAccepted(context, true).catch(() => {
            this.prompt().showToast({ message: $r('app.string.toast_privacy_save_failed') });
          });
        },
        onDecline: () => {
          this.privacyDialogController?.close();
          context.terminateSelf();
        },
        onOpenPolicy: () => {
          this.openPrivacyPolicy();
        }
      }),
      autoCancel: false,
      alignment: DialogAlignment.Center
    });
    PrivacyConsentHelper.isPrivacyAccepted(context).then((accepted) => {
      if (!accepted) {
        this.privacyDialogController?.open();
      }
    }).catch(() => {
      // ignore prefs read errors on first launch
    });
    this.radarActive = true;
    this.syncPageOrientation(this.pageAreaWidth, this.pageAreaHeight);
    this.refreshIdleRadarSize();
  }

  onPageHide(): void {
    this.foreground = false;
    this.radarActive = false;
  }

  onPageShow(): void {
    this.foreground = true;
    this.radarActive = this.paths.size() === 0;
    this.syncPageOrientation(this.pageAreaWidth, this.pageAreaHeight);
    this.refreshIdleRadarSize();
  }

  private openPrivacyPolicy(): void {
    const want: Want = {
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: privacyPolicyUrlForLanguage(this.abilityContext().config.language)
    };
    this.abilityContext().startAbility(want).catch(() => {
      this.prompt().showToast({ message: $r('app.string.toast_open_policy_failed') });
    });
  }

  private async onPrimaryAction(tools: boolean = false): Promise<void> {
    if (this.actionInFlight) {
      return;
    }
    try {
      this.actionInFlight = true;
      const accepted = await PrivacyConsentHelper.isPrivacyAccepted(this.abilityContext());
      if (!accepted) {
        this.privacyDialogController?.open();
        return;
      }
      if (tools) {
        const menu: ToolRoute = { kind: ToolView.Menu };
        this.paths.pushPathByName('tools', menu);
      } else {
        this.openHomeInventory();
      }
    } catch (_err) {
      this.prompt().showToast({ message: $r('app.string.toast_action_failed') });
    } finally {
      this.actionInFlight = false;
    }
  }

  private refreshIdleRadarSize(): void {
    if (this.pageLandscape) {
      if (this.landscapeRadarColumnWidth <= 0 || this.landscapeRadarColumnHeight <= 0) {
        return;
      }
      this.idleRadarCanvasSize = computeRadarCanvasSize(
        this.landscapeRadarColumnWidth,
        this.landscapeRadarColumnHeight,
        true,
        false
      );
      return;
    }
    if (this.pageAreaWidth <= 0 || this.pageAreaHeight <= 0) {
      return;
    }
    const zoneW = radarZoneWidth(this.pageAreaWidth, false);
    this.idleRadarCanvasSize = computeRadarCanvasSize(
      zoneW,
      this.pageAreaHeight,
      false,
      false
    );
  }

  private syncLandscapeRadarColumn(width: number, height: number): void {
    if (width > 0 && height > 0) {
      this.landscapeRadarColumnWidth = width;
      this.landscapeRadarColumnHeight = height;
      this.refreshIdleRadarSize();
    }
  }

  private syncPageAreaFromChange(width: number, height: number): void {
    if (width > 0 && height > 0) {
      this.pageAreaWidth = width;
      this.pageAreaHeight = height;
      this.syncPageOrientation(width, height);
      this.refreshIdleRadarSize();
    }
  }

  onWindowMetricsChanged(): void {
    if (this.mainWindowWidth > 0 && this.mainWindowHeight > 0) {
      this.applyPageLandscape(this.mainWindowWidth, this.mainWindowHeight);
    } else {
      this.applyPageLandscape(this.pageAreaWidth, this.pageAreaHeight);
    }
    this.refreshIdleRadarSize();
  }

  private applyPageLandscape(width: number, height: number): void {
    if (width > 0 && height > 0) {
      this.pageLandscape = isLandscapeLayout(width, height);
    }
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

  private openHomeInventory(): void {
    this.paths.pushPathByName('inventory', null);
  }

  private toolTitle(target: ToolRoute): string {
    switch (target.kind) {
      case ToolView.Signal: return this.label($r('app.string.tools_signal'));
      case ToolView.Reports: return this.label($r('app.string.tools_reports'));
      case ToolView.Bluetooth: return this.label($r('app.string.tools_ble'));
      case ToolView.Printer: return this.label($r('app.string.tools_ipp'));
      default: return this.label($r('app.string.tools_home'));
    }
  }

  @Builder
  toolsButton() {
    Button(this.label($r('app.string.tools_home')))
      .height(44)
      .fontColor(AppleTheme.PRIMARY)
      .backgroundColor(AppleTheme.ROW_SELECTED)
      .onClick(() => { this.onPrimaryAction(true); })
  }

  @Builder
  destination(name: string, param: Object) {
    NavDestination() {
      if (name === 'tools') {
        DeviceTools({ model: this.workbenchModel, paths: this.paths, route: param as ToolRoute, active: this.foreground })
      } else if (name === 'inventory') {
        HomeInventory({ model: this.workbenchModel, paths: this.paths,
          active: this.inventoryVisible && this.foreground })
      } else if (name === 'workbench') {
        DeviceWorkbench({ model: this.workbenchModel, paths: this.paths, target: param as string })
      }
    }
    .title(name === 'tools' ? this.toolTitle(param as ToolRoute) : '')
    .hideTitleBar(name !== 'tools')
    .onShown(() => {
      this.radarActive = false;
      this.inventoryVisible = name === 'inventory';
    })
    .onHidden(() => {
      if (name === 'inventory') {
        this.inventoryVisible = false;
      }
      this.radarActive = this.paths.size() === 0;
    })
  }

  @Builder
  idleRadarBlock() {
    Stack({ alignContent: Alignment.Center }) {
      BleDiscoveryRadar({
        active: this.radarActive,
        devices: [],
        selectedDeviceId: $idleRadarSelectionId,
        canvasSize: this.idleRadarCanvasSize
      })
    }
    .width('100%')
    .height(this.idleRadarCanvasSize)
    .alignContent(Alignment.Center)
  }

  @Builder
  idlePortraitHeadline() {
    Column({ space: 8 }) {
      Text($r('app.string.EntryAbility_label'))
        .fontSize(AppleTheme.FONT_TITLE)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppleTheme.INK)
        .letterSpacing(-0.5)
        .textAlign(TextAlign.Center)
        .width('100%')
      Text($r('app.string.home_idle_caption'))
        .fontSize(AppleTheme.FONT_BODY)
        .fontColor(AppleTheme.INK_MUTED)
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  idlePrimaryButton() {
    Button($r('app.string.btn_home_inventory'))
      .fontSize(AppleTheme.FONT_BODY)
      .fontColor(AppleTheme.CANVAS)
      .backgroundColor(AppleTheme.PRIMARY)
      .borderRadius(AppleTheme.RADIUS_PILL)
      .padding({ left: 22, right: 22, top: 11, bottom: 11 })
      .accessibilityText($r('app.string.a11y_home_inventory'))
      .onClick(() => {
        this.onPrimaryAction();
      })
  }

  @Builder
  idleLandscapeHeader() {
    Row() {
      Blank()
        .layoutWeight(1)
      Text($r('app.string.EntryAbility_label'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppleTheme.INK)
      Blank()
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ bottom: 4 })
  }

  @Builder
  idleLandscapePrimaryButton() {
    Button($r('app.string.btn_home_inventory'))
      .fontSize(AppleTheme.FONT_BODY)
      .fontColor(AppleTheme.CANVAS)
      .backgroundColor(AppleTheme.PRIMARY)
      .borderRadius(AppleTheme.RADIUS_PILL)
      .width('100%')
      .padding({ left: 22, right: 22, top: 11, bottom: 11 })
      .accessibilityText($r('app.string.a11y_home_inventory'))
      .onClick(() => {
        this.onPrimaryAction();
      })
  }

  @Builder
  idleLandscapeRail() {
    Column({ space: 8 }) {
      this.idleLandscapePrimaryButton()
      this.toolsButton()
      Text($r('app.string.home_idle_caption'))
        .fontSize(AppleTheme.FONT_CAPTION)
        .fontColor(AppleTheme.INK_MUTED)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
      Blank()
        .layoutWeight(1)
      Row() {
        this.idlePrivacyLink()
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
    }
    .width(LANDSCAPE_RIGHT_RAIL_WIDTH)
    .height('100%')
    .padding(8)
    .backgroundColor(AppleTheme.CANVAS)
    .clip(true)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  idlePrivacyLink() {
    Text($r('app.string.label_privacy'))
      .fontSize(AppleTheme.FONT_CAPTION)
      .fontColor(AppleTheme.PRIMARY)
      .accessibilityText($r('app.string.a11y_privacy'))
      .onClick(() => this.openPrivacyPolicy())
  }

  @Builder
  idlePortraitBody() {
    Column({ space: 20 }) {
      this.idleRadarBlock()
      this.idlePortraitHeadline()
      this.toolsButton()
      Row() {
        this.idlePrimaryButton()
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      Row() {
        this.idlePrivacyLink()
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  idleLandscapeBody() {
    Column({ space: 12 }) {
      this.idleLandscapeHeader()
      Row({ space: 12 }) {
        Column() {
          this.idleRadarBlock()
        }
        .layoutWeight(1)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .clip(true)
        .onAreaChange((_old, area) => {
          this.syncLandscapeRadarColumn(area.width as number, area.height as number);
        })

        this.idleLandscapeRail()
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  idleView() {
    Column() {
      if (this.pageLandscape) {
        Column() {
          this.idleLandscapeBody()
        }
        .width('100%')
        .height('100%')
      } else {
        Scroll() {
          this.idlePortraitBody()
        }.width('100%').layoutWeight(1)
      }
    }
    .layoutWeight(1)
    .width('100%')
    .height('100%')
    .justifyContent(this.pageLandscape ? FlexAlign.Start : FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(this.pageLandscape
      ? { left: 16, right: 16, top: 12, bottom: 12 }
      : { left: 24, right: 24, top: 24, bottom: 24 })
    .backgroundColor(AppleTheme.CANVAS)
  }

  private label(resource: Resource): string {
    try {
      return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? '';
    } catch (_) {
      return '';
    }
  }

  build() {
    Navigation(this.paths) {
      Column() {
        this.idleView()
      }
      .width('100%')
      .height('100%')
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .navDestination(this.destination)
    .width('100%')
    .height('100%')
    .backgroundColor(AppleTheme.CANVAS)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAreaChange((_old, area) => {
      this.syncPageAreaFromChange(area.width as number, area.height as number);
    })
  }
}
