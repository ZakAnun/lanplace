import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read = path => readFileSync(new URL('../entry/src/main/' + path, import.meta.url), 'utf8');
test('home owns navigation and keeps the privacy gate', () => {
  assert.deepEqual(JSON.parse(read('resources/base/profile/main_pages.json')).src, ['pages/Home']);
  const home = read('ets/pages/Home.ets');
  assert.match(home, /Navigation\(this.paths\)/);
  assert.match(home, /isPrivacyAccepted/);
  for (const page of ['Home', 'HomeInventory', 'DeviceWorkbench']) {
    assert.doesNotMatch(read('ets/pages/' + page + '.ets'), /getRouter\(/);
  }
});

test('inventory delegates scanning to the nearby view model', () => {
  const page = read('ets/pages/HomeInventory.ets');
  assert.ok(page.includes('InventoryViewModel'));
  assert.doesNotMatch(page, /HomeInventoryCoordinator|ScanFilterHolder|BleScanCoordinator/);
});

test('release scans cannot select simulated results', () => {
  const dir = '../commons/connectivity/src/main/ets/features/discovery/data/';
  for (const file of ['BleScanCoordinator', 'MdnsScanService']) {
    const code = readFileSync(new URL(dir + file + '.ets', import.meta.url), 'utf8');
    assert.match(code, /DEBUG && .*DeviceEnvironment\.isSimulator\(\)/);
  }
});

test('new tool panels use V2 and localized resources', () => {
  for (const name of ['reports', 'diagnostics']) {
    const panel = name[0].toUpperCase() + name.slice(1) + 'Panel.ets';
    const code = readFileSync(new URL('../features/' + name + '/src/main/ets/presentation/' + panel, import.meta.url), 'utf8');
    assert.match(code, /@ComponentV2/);
    assert.doesNotMatch(code, /@State|@Prop\b|[\u4e00-\u9fff]/);
  }
});

test('phone compatibility uses rounded views for radar decoration', () => {
  for (const file of ['BleDiscoveryRadar', 'HomeInventoryPanel', 'InventoryDiscoveryRadar']) {
    const dir = '../features/nearby/src/main/ets/features/discovery/presentation/';
    const code = readFileSync(new URL(dir + file + '.ets', import.meta.url), 'utf8');
    assert.ok(!code.includes('Circle()'), file);
  }
  assert.ok(!read('ets/entryability/EntryAbility.ets').includes('setWindowBackgroundColor('));
});
