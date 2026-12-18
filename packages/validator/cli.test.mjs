import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const CLI = path.join(HERE, 'cli.mjs');
const ROOT = path.resolve(HERE, '..', '..');

function run(args) {
  try {
    const stdout = execFileSync(process.execPath, [CLI, ...args], { cwd: ROOT, encoding: 'utf8' });
    return { code: 0, stdout };
  } catch (err) {
    return { code: err.status ?? 1, stdout: String(err.stdout ?? '') };
  }
}

test('三份示例配置包全部通过校验', () => {
  const { code, stdout } = run([
    'packages/samples/sample-monsters.pack.json',
    'packages/samples/sample-activity.pack.json',
    'packages/samples/sample-library.pack.json',
  ]);
  assert.equal(code, 0, stdout);
  assert.match(stdout, /3 通过 \/ 0 失败/u);
});

test('故意写坏的包会失败并报出结构问题', () => {
  const { code, stdout } = run(['packages/validator/fixtures/broken.pack.json']);
  assert.equal(code, 1);
  assert.match(stdout, /不匹配格式/u);
  assert.match(stdout, /缺少必填字段 "spd"/u);
  assert.match(stdout, /不允许的字段 "unknownField"/u);
});

test('跨引用错误也会被同时报出，不必改一轮跑一轮', () => {
  const { stdout } = run(['packages/validator/fixtures/broken.pack.json']);
  assert.match(stdout, /引用的技能 "not_exist_skill" 既不在本包，也不是内置技能/u);
  assert.match(stdout, /引用的物品 "no_such_item" 不存在/u);
  assert.match(stdout, /min\(5\) 不能大于 max\(2\)/u);
});

test('内置境界材料（m_base_* / m_stage_* 等）被视为合法引用', () => {
  const { code, stdout } = run(['packages/samples/sample-monsters.pack.json']);
  assert.equal(code, 0, stdout);
});
