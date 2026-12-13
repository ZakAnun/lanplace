import resolutionTest from './Resolution.test';
import bytesHexTest from './BytesHex.test';
import scanSessionTest from './ScanSession.test';
import gattWriteQueueTest from './GattWriteQueue.test';
import bleAdvertParserTest from './BleAdvertParser.test';
import advertHistoryTest from './AdvertHistory.test';
import deviceEnvironmentTest from './DeviceEnvironment.test';
import rssiRingBufferTest from './RssiRingBuffer.test';
import scanUiLabelsTest from './ScanUiLabels.test';
import sigCharacteristicNamesTest from './SigCharacteristicNames.test';
import gattConnectionRegistryTest from './GattConnectionRegistry.test';
import httpHeadProbeTest from './HttpHeadProbe.test';

export default function testsuite() {
  resolutionTest();
  bytesHexTest();
  scanSessionTest();
  gattWriteQueueTest();
  bleAdvertParserTest();
  advertHistoryTest();
  deviceEnvironmentTest();
  rssiRingBufferTest();
  scanUiLabelsTest();
  sigCharacteristicNamesTest();
  gattConnectionRegistryTest();
  httpHeadProbeTest();
}
