export const SCAN_TIMEOUT_MS: number = 30000;
/**
 * 强制 Mock BLE（忽略是否真机）。模拟器上默认由 DeviceEnvironment.isSimulator() 自动开启 Mock。
 * 真机临时演示 Mock 时可改为 true。
 */
export const ENABLE_MOCK_BLE_SCAN: boolean = false;
