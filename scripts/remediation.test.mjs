import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read = name => readFileSync(new URL('../' + name, import.meta.url), 'utf8');
test('diagnostics no longer maintains a second static scanning owner', () => {
  const source = read('entry/src/main/ets/entryability/DeviceCheckSource.ets');
  assert.doesNotMatch(source, /static owner/);
  assert.match(source, /ScanSession/);
});
test('shared diagnostic contract contains explicit states and per-position statistics', () => {
  const draft = read('commons/foundation/src/main/ets/ReportDraft.ets');
  for (const symbol of ['CheckKind','CheckState','CheckMetrics','positionA','positionB','steps']) {
    assert.ok(draft.includes(symbol), symbol);
  }
});

test('report database remains excluded from backup without changing its path', () => {
  const backup = JSON.parse(read('entry/src/main/resources/base/profile/backup_config.json'));
  assert.deepEqual(backup.excludes, ['data/storage/el2/database/']);
});

test('report persistence avoids synchronous database calls on presentation threads', () => {
  const store = read('features/reports/src/main/ets/data/ReportStore.ets');
  assert.doesNotMatch(store, /querySqlSync|insertSync|updateSync|deleteSync|executeSync/);
  assert.match(store, /await db\.querySql\(/);
  assert.match(store, /await db\.insert\(/);
});
