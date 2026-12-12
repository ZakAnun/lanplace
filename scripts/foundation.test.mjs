import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');

test('entry uses the foundation HAR public surface', () => {
  const entry = read('entry/src/main/ets/entryability/EntryAbility.ets');
  assert.ok(entry.includes("from 'foundation'"));
  const api = read('commons/foundation/Index.ets');
  for (const name of ['AppleTheme', 'WindowLayoutStore']) {
    assert.match(api, new RegExp('\\b' + name + '\\b'));
  }
});

test('window storage keys remain compatible with existing ArkUI links', () => {
  const store = read('commons/foundation/src/main/ets/layout/WindowLayoutStore.ets');
  assert.match(store, /WIDTH_KEY: string = 'mainWindowWidth'/);
  assert.match(store, /HEIGHT_KEY: string = 'mainWindowHeight'/);
});
