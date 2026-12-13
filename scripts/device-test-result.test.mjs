import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { checkDeviceTestOutput } from './device-test-result.mjs';

test('accepts zero result code', () => {
  assert.deepEqual(checkDeviceTestOutput('TestFinished-ResultCode: 0\nuser test finished.'), {
    code: 0,
    message: ''
  });
});

test('rejects non-zero result code even when hdc exits successfully', () => {
  assert.throws(
    () => checkDeviceTestOutput('TestFinished-ResultCode: -2\nTestFinished-ResultMsg: TestAbility failed'),
    /TestAbility failed/
  );
});

test('rejects missing result marker', () => {
  assert.throws(() => checkDeviceTestOutput('user test finished'), /missing/);
});

test('instrumented runner separates brittle UI flow from the static ohosTest suite', () => {
  const suite = readFileSync(new URL('../entry/src/ohosTest/ets/test/List.test.ets', import.meta.url), 'utf8');
  const runner = readFileSync(new URL('./run_emulator_agc_tests.sh', import.meta.url), 'utf8');
  assert.doesNotMatch(suite, /AgcAuditFlow/);
  assert.match(runner, /device-test-result\.mjs/);
  assert.match(runner, /verify_device_flows\.py/);
  assert.match(runner, /RUN_OHOS_TEST/);
});
