import {
  InventoryDeviceKind,
  WorkbenchTabId,
  InventoryViewModel,
  WorkbenchShell
} from 'nearby';

@Component
export struct DeviceWorkbench {
  model: InventoryViewModel = new InventoryViewModel();
  paths: NavPathStack = new NavPathStack();
  target: string = '';
  @State deviceKey: string = '';
  @State kind: InventoryDeviceKind = InventoryDeviceKind.Ble;
  @State displayName: string = '';
  @State detailLine: string = '';
  @State extraLine: string = '';
  @State initialTab: WorkbenchTabId = WorkbenchTabId.Overview;

  aboutToAppear(): void {
    this.deviceKey = this.target;
    this.resolveDeviceMeta();
  }

  private resolveDeviceMeta(): void {
    const item = this.model.find(this.deviceKey);
    if (!item) {
      this.deviceKey = '';
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.tools_stale') });
      this.paths.pop();
      return;
    }
    this.kind = item.kind;
    this.displayName = item.displayName;
    this.detailLine = item.detailLine;
    this.extraLine = item.extraLine;
  }

  build() {
    Column() {
      WorkbenchShell({
        onBack: () => { this.paths.pop(); },
        deviceKey: this.deviceKey,
        kind: this.kind,
        displayName: this.displayName,
        detailLine: this.detailLine,
        extraLine: this.extraLine,
        initialTab: this.initialTab
      })
        .width('100%')
        .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
