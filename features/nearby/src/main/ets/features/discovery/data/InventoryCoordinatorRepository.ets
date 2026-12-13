import { common } from '@kit.AbilityKit';
import { BleScanCoordinator } from 'connectivity';
import { HomeInventoryDevice } from '../domain/HomeInventoryDevice';
import { InventoryRepository } from '../domain/InventoryRepository';
import { HomeInventoryCoordinator } from './HomeInventoryCoordinator';

export class InventoryCoordinatorRepository implements InventoryRepository {
  private context: common.Context;

  constructor(context: common.Context) {
    this.context = context;
  }

  snapshot(): HomeInventoryDevice[] {
    return HomeInventoryCoordinator.snapshotDevices();
  }

  start(ble: boolean, lan: boolean,
    update: (rows: HomeInventoryDevice[]) => void,
    complete: () => void): boolean {
    return HomeInventoryCoordinator.start(this.context, update, complete, ble, lan);
  }

  stop(): void {
    HomeInventoryCoordinator.stop(false);
  }

  isDemo(): boolean {
    return BleScanCoordinator.useMockScan();
  }
}
