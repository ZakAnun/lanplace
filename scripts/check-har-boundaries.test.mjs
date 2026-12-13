import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { checkGraph } from './check-har-boundaries.mjs';

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), 'har-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  function write(file, content) {
    mkdirSync(dirname(join(root, file)), { recursive: true });
    writeFileSync(join(root, file), content);
  }
  function expect(file, rule) {
    const errors = checkGraph(root);
    assert.ok(errors.some(e => e.file === file && e.rule === rule), JSON.stringify(errors));
  }
  write('entry/oh-package.json5', "{ // consumer\n dependencies: {foundation:'file:../commons/foundation',}, }");
  write('commons/foundation/oh-package.json5', '{}');
  write('features/nearby/oh-package.json5', '{}');
  write('features/diagnostics/oh-package.json5', '{}');
  write('features/reports/oh-package.json5', '{}');
  return { root, write, expect };
}

test('reverse manifest edge closes a cycle', t => {
  const { write, expect } = fixture(t);
  const file = 'commons/foundation/oh-package.json5';
  write(file, "{dependencies:{entry:'file:../../entry'}}");
  expect(file, 'forbidden-dependency');
  expect(file, 'cycle');
});

for (const [rule, code] of [
  ['forbidden-dependency', "export * from 'reports'"],
  ['deep-import', "import 'foundation/src/main/ets/theme'"],
  ['deep-import', "import('../../../../../commons/foundation/Index')"],
  ['undeclared-dependency', "import { Theme } from 'foundation'"],
  ['domain-platform', "import type {\n Context } from /* kit */ '@kit.AbilityKit'"],
  ['domain-layer', "export { Repo } from '../data/Repo'"]
]) {
  test(rule + ' ' + code, t => {
    const { write, expect } = fixture(t);
    const file = 'features/nearby/src/ets/domain/Test.ets';
    write(file, code);
    expect(file, rule);
  });
}

test('public API and intra-module exports are allowed', t => {
  const { root, write } = fixture(t);
  write('entry/src/main/ets/App.ets', "import { Theme } from 'foundation' // import 'reports/src'");
  write('commons/foundation/Index.ets', "export { Theme } from './src/main/ets/Theme'");
  assert.deepEqual(checkGraph(root), []);
});

test('domain may import a contract but not a data implementation via Index', t => {
  const { root, write, expect } = fixture(t);
  write('features/nearby/oh-package.json5', "{dependencies:{connectivity:'file:../../commons/connectivity'}}");
  write('commons/connectivity/oh-package.json5', '{}');
  write('commons/connectivity/Index.ets', `
    export { Api } from './src/main/ets/domain/Api';
    export { Repo as DefaultRepo } from './src/main/ets/data/Repo';`);
  const file = 'features/nearby/src/main/ets/domain/UseCase.ets';
  write(file, "import type { Api } from 'connectivity'");
  assert.deepEqual(checkGraph(root), []);
  write(file, "import { Api, DefaultRepo as Repo } from 'connectivity'");
  expect(file, 'domain-layer');
});

test('devDependencies are only available to tests', t => {
  const { root, write, expect } = fixture(t);
  write('entry/oh-package.json5', "{devDependencies:{foundation:'file:../commons/foundation'}}");
  const code = "import { Theme } from 'foundation'";
  write('entry/src/test/Theme.test.ets', code);
  assert.deepEqual(checkGraph(root), []);
  const file = 'entry/src/main/ets/App.ets';
  write(file, code);
  expect(file, 'undeclared-dependency');
});

test('layered features reject presentation-to-data and root implementation files', t => {
  const { write, expect } = fixture(t);
  const panel = 'features/diagnostics/src/main/ets/presentation/Panel.ets';
  write(panel, "import { Repo } from '../data/Repo'");
  expect(panel, 'presentation-layer');

  const reportPanel = 'features/reports/src/main/ets/ReportsPanel.ets';
  write(reportPanel, 'export class ReportsPanel {}');
  expect(reportPanel, 'unlayered-feature-file');
});

test('presentation may use public value contracts but not data implementations', t => {
  const { root, write, expect } = fixture(t);
  write('features/nearby/oh-package.json5', "{dependencies:{connectivity:'file:../../commons/connectivity'}}");
  write('commons/connectivity/oh-package.json5', '{}');
  write('commons/connectivity/Index.ets', `
    export { State } from './src/main/ets/shared/State';
    export { Locale } from './src/main/ets/shared/platform/Locale';
    export { Repo } from './src/main/ets/data/Repo';`);
  const file = 'features/nearby/src/main/ets/features/discovery/presentation/Panel.ets';
  write(file, "import { State, Locale } from 'connectivity'");
  assert.deepEqual(checkGraph(root), []);
  write(file, "import { Repo } from 'connectivity'");
  expect(file, 'presentation-layer');
});
