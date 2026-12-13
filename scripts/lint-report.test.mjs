import test from 'node:test';
import assert from 'node:assert/strict';
import { lintErrors, lintWarnings } from './lint-report.mjs';

test('warnings do not fail CI', () => {
  const report = [{ filePath: 'A.ets', messages: [{ severity: 'warn', message: 'perf' }] }];
  assert.deepEqual(lintErrors(report), []);
  assert.equal(lintWarnings(report), 1);
});

test('errors fail CI', () => {
  const report = [{
    filePath: 'A.ets',
    messages: [{ severity: 'error', line: 3, message: 'bad' }]
  }];
  assert.deepEqual(lintErrors(report), [{
    filePath: 'A.ets', line: 3, message: 'bad'
  }]);
});
