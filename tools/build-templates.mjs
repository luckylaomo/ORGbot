#!/usr/bin/env node
/**
 * 生成官方「插件开发模板」。
 *
 * 目的：让插件作者不用从零猜格式。每个模板都是一个能真正装进 APP、
 * 能打开编辑的完整插件包，代码和 JSON 都可以直接照抄修改。
 *
 * 用法：node tools/build-templates.mjs
 * 输出：plugins/dist/*.zip
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { makeZip } from './lib/zip.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const OUT = path.join(ROOT, 'plugins', 'dist');

/** 所有字段类型各来一个，方便作者对照。 */
const ALL_FIELD_KINDS = [
  { key: 'name', label: '名称', kind: 'text', section: '基础' },
  { key: 'id', label: 'id', kind: 'text', section: '基础', monospace: true, hint: '小写字母开头' },
  { key: 'desc', label: '描述', kind: 'longText', section: '基础' },
  { key: 'hp', label: '气血', kind: 'integer', section: '数值', min: 1, max: 999999 },
  { key: 'rate', label: '系数', kind: 'decimal', section: '数值', min: 0, max: 100 },
  { key: 'elite', label: '是否为精英', kind: 'toggle', section: '数值' },
  { key: 'tier', label: '档次', kind: 'choice', section: '分类', options: ['普通', '精英', '首领'] },
  { key: 'tags', label: '标签', kind: 'multiChoice', section: '分类', options: ['火', '水', '木', '金', '土'] },
];

const templates = [
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.blank',
      name: '空白插件模板',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '最小可运行插件：一个列表、两个字段。适合从零开始写自己的插件。',
      tags: ['模板', '入门'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'items',
          label: '条目',
          icon: 'inventory_2_outlined',
          mode: 'list',
          source: 'items.json',
          titleField: 'name',
          subtitleFields: ['id'],
          fields: [
            { key: 'name', label: '名称', kind: 'text', section: '基础' },
            { key: 'id', label: 'id', kind: 'text', section: '基础', monospace: true },
          ],
        },
      ],
    },
    data: { 'items.json': [] },
    readme: `# 空白插件模板

最小可运行结构：

- \`org.plugin.json\` —— 清单，必须有 id / name / version
- \`ui/panels.json\` —— 界面定义，sections 数组
- \`data/items.json\` —— 内容数据，空数组即可

改法：把 id 改成你自己的（如 \`you.myplugin\`），加字段，加数据。
`,
  },
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.fields',
      name: '字段类型示例',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '把 7 种字段类型全用一遍：文本、长文本、整数、小数、开关、单选、多选。',
      tags: ['模板', '字段'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'entities',
          label: '示例实体',
          icon: 'widgets_outlined',
          mode: 'list',
          source: 'entities.json',
          titleField: 'name',
          subtitleFields: ['tier', 'hp'],
          fields: ALL_FIELD_KINDS,
        },
      ],
    },
    data: {
      'entities.json': [
        {
          name: '示例实体',
          id: 'sample_entity',
          desc: '这是一条示例数据，可以直接改。',
          hp: 1200,
          rate: 1.5,
          elite: true,
          tier: '精英',
          tags: ['火', '金'],
        },
      ],
    },
    readme: `# 字段类型示例

对照 \`ui/panels.json\` 看每种 kind 怎么写：

| kind | 渲染成 | 关键属性 |
|---|---|---|
| text | 单行输入 | monospace 可设等宽 |
| longText | 多行输入 | — |
| integer | 整数输入 | min / max 限制范围 |
| decimal | 小数输入 | min / max |
| toggle | 开关 | 值存 true/false |
| choice | 下拉单选 | options 字符串数组 |
| multiChoice | 芯片多选 | options，值存字符串数组 |
`,
  },
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.singleton',
      name: '单例配置模板',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '演示 mode: singleton —— 整个分区只有一份配置，适合全局参数（货币、上限、开关）。',
      tags: ['模板', '配置'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'config',
          label: '全局配置',
          icon: 'tune',
          mode: 'singleton',
          source: 'config.json',
          titleField: 'title',
          fields: [
            { key: 'title', label: '配置名', kind: 'text', section: '基础' },
            { key: 'dailyLimit', label: '每日上限', kind: 'integer', section: '规则', min: 0, max: 9999 },
            { key: 'cooldown', label: '冷却（秒）', kind: 'integer', section: '规则', min: 0, max: 86400 },
            { key: 'enabled', label: '启用', kind: 'toggle', section: '规则' },
            { key: 'currency', label: '货币名', kind: 'choice', section: '规则', options: ['灵石', '金币', '积分'] },
            { key: 'announce', label: '公告文本', kind: 'longText', section: '文案' },
          ],
        },
      ],
    },
    data: {
      'config.json': {
        title: '示例全局配置',
        dailyLimit: 10,
        cooldown: 60,
        enabled: true,
        currency: '灵石',
        announce: '欢迎使用 ORG 插件。',
      },
    },
    readme: `# 单例配置模板

\`mode: "singleton"\` 时，\`data/config.json\` 是一个对象而不是数组。
界面上不会出现"新增/删除"，只渲染一份表单，改完即保存。

适合：全局开关、每日上限、货币名、公告文案。
`,
  },
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.full',
      name: '完整插件示例',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '多分区 + 列表与单例混用 + 运行时入口占位，接近真实插件的结构。',
      tags: ['模板', '进阶'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      runtime: { entry: 'runtime/src/main.js', node: '>=22.5.0' },
      permissions: ['config:read', 'config:write', 'message:send'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'monsters',
          label: '怪物',
          icon: 'cruelty_free_outlined',
          mode: 'list',
          source: 'monsters.json',
          titleField: 'name',
          subtitleFields: ['tier', 'hp'],
          fields: [
            { key: 'name', label: '名称', kind: 'text', section: '基础' },
            { key: 'id', label: 'id', kind: 'text', section: '基础', monospace: true },
            { key: 'tier', label: '档次', kind: 'choice', section: '基础', options: ['普通', '精英', '首领'] },
            { key: 'desc', label: '描述', kind: 'longText', section: '基础' },
            { key: 'hp', label: '气血', kind: 'integer', section: '数值', min: 1, max: 100000000 },
            { key: 'atk', label: '攻击', kind: 'integer', section: '数值', min: 0, max: 100000000 },
            { key: 'def', label: '防御', kind: 'integer', section: '数值', min: 0, max: 100000000 },
          ],
        },
        {
          id: 'rewards',
          label: '奖励表',
          icon: 'redeem_outlined',
          mode: 'list',
          source: 'rewards.json',
          titleField: 'name',
          subtitleFields: ['item', 'amount'],
          fields: [
            { key: 'name', label: '奖励名', kind: 'text', section: '基础' },
            { key: 'item', label: '物品 id', kind: 'text', section: '基础', monospace: true },
            { key: 'amount', label: '数量', kind: 'integer', section: '基础', min: 1, max: 99999 },
            { key: 'chance', label: '概率 %', kind: 'decimal', section: '基础', min: 0, max: 100 },
          ],
        },
        {
          id: 'settings',
          label: '插件设置',
          icon: 'settings_outlined',
          mode: 'singleton',
          source: 'settings.json',
          titleField: 'title',
          fields: [
            { key: 'title', label: '设置名', kind: 'text', section: '基础' },
            { key: 'enabled', label: '启用插件', kind: 'toggle', section: '基础' },
            { key: 'maxDaily', label: '每日挑战上限', kind: 'integer', section: '规则', min: 0, max: 999 },
            { key: 'note', label: '备注', kind: 'longText', section: '规则' },
          ],
        },
      ],
    },
    data: {
      'monsters.json': [
        {
          name: '示例山猪',
          id: 'sample_boar',
          tier: '普通',
          desc: '一头普通的山猪。',
          hp: 320,
          atk: 42,
          def: 18,
        },
        {
          name: '示例山君',
          id: 'sample_tiger',
          tier: '首领',
          desc: '山中之王，会蓄势。',
          hp: 9800,
          atk: 380,
          def: 260,
        },
      ],
      'rewards.json': [
        { name: '基础掉落', item: 'equip_frag', amount: 1, chance: 100 },
        { name: '稀有掉落', item: 'm_base_引息', amount: 2, chance: 35 },
      ],
      'settings.json': {
        title: '示例插件设置',
        enabled: true,
        maxDaily: 5,
        note: '改完记得保存。',
      },
    },
    runtimeSource: `// 插件运行时入口的占位示例。
// 真正的服务端逻辑由 ORG Runtime 加载，这里只演示入口结构。
export function register(ctx) {
  ctx.on('message', async (event) => {
    if (event.content === '/ping') {
      await ctx.reply(event, 'pong');
    }
  });
}
`,
    readme: `# 完整插件示例

结构：

\`\`\`
org.plugin.json     清单（含 runtime 入口与权限声明）
ui/panels.json      三个分区：怪物（列表）、奖励表（列表）、插件设置（单例）
data/               对应的三份 JSON
runtime/src/main.js 服务端入口占位
\`\`\`

要点：
- 列表分区（mode: list）可以增删条目
- 单例分区（mode: singleton）只有一份，改完即存
- 权限要在 manifest 的 permissions 里声明，安装时会展示给用户
`,
  },
];

fs.mkdirSync(OUT, { recursive: true });

for (const tpl of templates) {
  const entries = [
    { path: 'org.plugin.json', data: JSON.stringify(tpl.manifest, null, 2) },
    { path: 'ui/panels.json', data: JSON.stringify(tpl.panels, null, 2) },
    { path: 'README.md', data: tpl.readme },
  ];
  for (const [name, data] of Object.entries(tpl.data)) {
    entries.push({ path: `data/${name}`, data: JSON.stringify(data, null, 2) });
  }
  if (tpl.runtimeSource) {
    entries.push({ path: 'runtime/src/main.js', data: tpl.runtimeSource });
  }

  const file = path.join(OUT, `${tpl.manifest.id}-${tpl.manifest.version}.zip`);
  fs.writeFileSync(file, makeZip(entries));
  const kb = (fs.statSync(file).size / 1024).toFixed(1);
  console.log(`✅ ${tpl.manifest.name} → plugins/dist/${path.basename(file)} (${kb} KB, ${entries.length} 文件)`);
}

console.log(`\n共 ${templates.length} 个模板，输出目录：${OUT}`);
