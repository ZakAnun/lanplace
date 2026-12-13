import inventoryVmTest from './InventoryViewModel.test';
import scanFilterTest from './ScanFilter.test';
import logEventBusTest from './LogEventBus.test';
import radarLayoutHelperTest from './RadarLayoutHelper.test';
import workbenchTabPolicyTest from './WorkbenchTabPolicy.test';
import tcpProbeTest from './TcpProbe.test';
import devicePickerSheetLayoutTest from './DevicePickerSheetLayout.test';
import radarDeviceLayoutTest from './RadarDeviceLayout.test';
import inventoryDeviceMergeTest from './InventoryDeviceMerge.test';
import mergeRegistryLinkStateTest from './mergeRegistryLinkState.test';
import radarOrbitGeometryTest from './RadarOrbitGeometry.test';
import sphereCameraMathTest from './SphereCameraMath.test';
import gattReadWriteTest from './GattReadWrite.test';
import gattConnectTest from './GattConnect.test';
import workbenchShellStateTest from './WorkbenchShellState.test';
import agcAuditLayoutTest from './AgcAuditLayout.test';

export default function testsuite() {
  inventoryVmTest();
  scanFilterTest();
  logEventBusTest();
  radarLayoutHelperTest();
  workbenchTabPolicyTest();
  tcpProbeTest();
  devicePickerSheetLayoutTest();
  radarDeviceLayoutTest();
  inventoryDeviceMergeTest();
  mergeRegistryLinkStateTest();
  radarOrbitGeometryTest();
  sphereCameraMathTest();
  gattReadWriteTest();
  gattConnectTest();
  workbenchShellStateTest();
  agcAuditLayoutTest();
}
