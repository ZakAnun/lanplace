import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');

test('privacy consent version advances for the new measurement and report purposes', () => {
  assert.match(read('entry/src/main/ets/shared/platform/Constants.ets'), /privacy_accepted_v5/);
});

test('published and source privacy pages describe measurement, structured reports and retention', () => {
  for (const path of ['legal/privacy-zh.html', 'docs/legal/privacy-zh.html']) {
    const page = read(path);
    assert.match(page, /2026-12-13/);
    assert.match(page, /位置 A\/B|位置 A、B|两个位置/);
    assert.match(page, /中位数|四分位|统计/);
    assert.match(page, /步骤|解析状态/);
    assert.match(page, /删除|清空/);
    assert.match(page, /备份/);
  }
  for (const path of ['legal/privacy-en.html', 'docs/legal/privacy-en.html']) {
    const page = read(path);
    assert.match(page, /2026-12-13/);
    assert.match(page, /positions? A and B|two positions/i);
    assert.match(page, /median|quartile|statistics/i);
    assert.match(page, /resolution|step/i);
    assert.match(page, /delete|clear/i);
    assert.match(page, /backup/i);
  }
});

test('in-app consent copy mentions signal measurement and local structured reports', () => {
  for (const path of [
    'entry/src/main/resources/base/element/string.json',
    'entry/src/main/resources/zh_CN/element/string.json'
  ]) {
    const json = JSON.parse(read(path));
    const body = json.string.find(item => item.name === 'privacy_dialog_body').value;
    assert.match(body, /信号测量|位置 A\/B|两个位置/);
    assert.match(body, /统计|中位数/);
  }
  for (const path of [
    'entry/src/main/resources/en/element/string.json',
    'entry/src/main/resources/en_US/element/string.json'
  ]) {
    const json = JSON.parse(read(path));
    const body = json.string.find(item => item.name === 'privacy_dialog_body').value;
    assert.match(body, /signal measurement|two positions/i);
    assert.match(body, /statistics|median/i);
  }
});
