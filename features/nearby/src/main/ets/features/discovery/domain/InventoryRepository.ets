import { HomeInventoryDevice } from './HomeInventoryDevice';

export interface PrinterSelection {
  key: string;
  name: string;
  serviceTypes: string[];
  host: string;
  port: number;
  txt: string;
}

export interface InventoryRepository {
  snapshot(): HomeInventoryDevice[];
  start(ble: boolean, lan: boolean,
    update: (rows: HomeInventoryDevice[]) => void,
    complete: () => void): boolean;
  stop(): void;
  isDemo(): boolean;
}
