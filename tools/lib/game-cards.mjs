/**
 * 两个游戏插件的卡片配置。
 *
 * 每个卡片都是 CardModel 的 JSON 形式：
 *   blocks —— 卡片正文的积木块（标题/副标题/正文/列表/进度条/引用/小字）
 *   rows   —— 按钮行，每行若干按钮
 *
 * 内容取自两个机器人真实的卡片实现，保持字段与文案一致，这样预览看到的就是
 * 玩家在 QQ 里看到的样子。
 */

/** 快捷构造积木块。 */
const title = (text) => ({ type: 'title', text });
const subtitle = (text) => ({ type: 'subtitle', text });
const text = (t) => ({ type: 'text', text: t });
const list = (items) => ({ type: 'list', items });
const divider = () => ({ type: 'divider' });
const quote = (t) => ({ type: 'quote', text: t });
const hint = (t) => ({ type: 'hint', text: t });
const progress = (label, value, max) => ({ type: 'progress', label, value, max });

/** 快捷构造按钮。 */
const cmd = (label, action) => ({ label, kind: 'command', action });
const evt = (label, action, data = {}) => ({ label, kind: 'event', action, data });

/** 一行按钮。 */
const row = (...buttons) => buttons;

/** 组装一张卡片。 */
const card = (blocks, rows) => ({ version: 1, blocks, rows });

// ---------------------------------------------------------------------------
// 长生渡
// ---------------------------------------------------------------------------

export const changshengCards = {
  'card_panel.json': card(
    [
      title('修士面板'),
      subtitle('道号 · 灵根 火木双灵根'),
      text('**境界** 引息境 · 一阶　**灵石** 12,480'),
      progress('修为', 3200, 12000),
      text('**气血** ███████░░░ 72%（860/1200）'),
      text('**战力** 1,240　**攻击** 186　**防御** 92　**灵力** 3'),
      text('**体力** █████████░ 186/200 · 每 3.6 分钟恢复 1 点'),
      text('**今日** 修炼 3/12 · 副本 1/1 · 采集 0/1'),
      quote('玄灯：数据不骗人。'),
    ],
    [
      row(cmd('修炼', '修炼'), cmd('突破', '突破'), cmd('副本', '副本')),
      row(cmd('秘境', '秘境'), cmd('背包', '背包'), cmd('面板', '面板')),
    ],
  ),

  'card_cultivate.json': card(
    [
      title('吐纳'),
      text('修为 +320'),
      progress('修为', 3520, 12000),
      hint('今日活跃已多，收益 ×0.15 时会有提示。'),
      quote('玄灯：先看清代价，再决定要不要惊动天命。'),
    ],
    [
      row(cmd('再修炼', '修炼'), cmd('面板', '面板')),
      row(cmd('副本', '副本'), cmd('任务', '任务')),
    ],
  ),

  'card_battle.json': card(
    [
      title('第 3 回合'),
      subtitle('道号 气血 860/1200 灵力 2/3'),
      text('**烬河守卫** ██████░░░░ 62%（3240/5200）　防御 180　你的攻击 186'),
      text('**意图** 蓄势　**弱点** 火'),
      text('**招式预告** 余烬开始向剑锋汇聚。'),
      text('**连招警示** 敌人刚完成蓄势，准备强力攻击；可选用破势技能尝试打断。'),
      hint('破防不足时，对它造成的伤害为正常伤害的 30%。'),
      quote('玄灯：换一张破势卡，或者叫上同门。'),
    ],
    [
      row(cmd('烬斩', 'bt.act'), cmd('裂岩诀 1灵', 'bt.act'), cmd('玄龟护身', 'bt.act')),
      row(evt('稳守', 'tactic', { id: 'guard' }), evt('观察', 'tactic', { id: 'observe' })),
      row(evt('撤退', 'tactic', { id: 'flee' })),
    ],
  ),

  'card_battle_end.json': card(
    [
      title('战斗胜利'),
      text('你以裂岩诀破开护体，刃锋穿过铁甲。'),
      text('**获得** 修为 +1800　灵石 +120 · 材料：引息灵材×3 · 新装备：烬河旧剑（凡品）'),
      quote('玄灯：记下了。'),
    ],
    [row(cmd('面板', '面板'), cmd('再战', '副本'), cmd('修炼', '修炼'))],
  ),

  'card_dungeon.json': card(
    [
      title('副本'),
      subtitle('今日已通关 1 次'),
      text('**普通 · 荒野外围**　推荐 引息境　掉落 引息灵材'),
      text('**精英 · 铁背岭**　推荐 开脉境　掉落 妖核、装备碎片'),
      text('**首领 · 无名古墓**　推荐 凝元境　掉落 境界材料、悟道页'),
      divider(),
      hint('每次进入消耗 20 点体力，灵脉巡游 30 点。'),
      quote('玄灯：打不过就换一张破势卡。'),
    ],
    [
      row(cmd('普通', '副本'), cmd('精英', '副本'), cmd('首领', '副本')),
      row(cmd('面板', '面板'), cmd('秘境', '秘境')),
    ],
  ),

  'card_breakthrough.json': card(
    [
      title('突破 · 引息境 九阶 → 开脉境'),
      text('**成功率** 100%　**消耗** 修为 12,000'),
      text('**当前** 修为 12,000 / 12,000　灵石 12,480'),
      text('**突破后** 气血上限 +45　攻击 +6　防御 +4'),
      hint('突破失败不会跌境，只损失本次消耗的修为。'),
      quote('玄灯：九阶圆满，可以试了。'),
    ],
    [
      row(cmd('确认突破', '突破'), cmd('再等等', '面板')),
    ],
  ),
};

// ---------------------------------------------------------------------------
// 橘子修仙传
// ---------------------------------------------------------------------------

export const juziCards = {
  'card_panel.json': card(
    [
      title('修士面板'),
      subtitle('橘右京【ID 1024】· 筑基境 · 火灵根 · 修炼 x1.42'),
      text('**战力 12.4万** · 崭露头角'),
      text('攻 3,240　防 1,820　血 24,000　速 96　神 12'),
      progress('修为', 8600, 24000),
      text('灵石 4.82万 · 灵草 320 · 体力 180/200'),
      text('功法x1.20 · 法宝青玉葫芦 · 道侣苏小小 · 宗门橘园'),
      divider(),
      text('**今日修为** ████░░░░░░ 8,600/24,000　满额后收益 ×0.3'),
      quote('🍊 橘子：数据不骗人。'),
    ],
    [
      row(cmd('修炼', '修炼'), cmd('游历', '游历'), cmd('战斗', '战斗')),
      row(cmd('炼丹', '炼丹'), cmd('背包', '背包'), cmd('面板', '面板')),
    ],
  ),

  'card_today.json': card(
    [
      title('今日'),
      subtitle('第 3 天 · 天气 灵潮'),
      list([
        '修炼 3 次（上限 12）',
        '副本 1 次（上限 2）',
        '游历 0 次（上限 3）',
        '炼丹 1 次',
      ]),
      text('**今日修为** 8,600 / 2.4万'),
      hint('满额后修为收益 ×0.3，次日重置。'),
      quote('🍊 橘子：别急着刷满，明天还有。'),
    ],
    [row(cmd('修炼', '修炼'), cmd('游历', '游历'), cmd('任务', '任务'))],
  ),

  'card_fight.json': card(
    [
      title('第 2 回合'),
      subtitle('橘右京 气血 2,400/2,400 · 战力 12.4万'),
      text('**妖兽 · 赤目狼王** 战力 8.6万 ████░░░░░░ 40%（1,200/3,000）'),
      text('**意图** 扑咬　**弱点** 水'),
      text('上一回合：你以火球术造成 320 伤害。'),
      quote('🍊 橘子：它怕水。'),
    ],
    [
      row(cmd('火球术', 'fight.act'), cmd('水箭术 1灵', 'fight.act')),
      row(evt('防御', 'fight.tactic', { id: 'guard' }), evt('逃跑', 'fight.tactic', { id: 'flee' })),
    ],
  ),

  'card_alchemy.json': card(
    [
      title('炼丹'),
      subtitle('炉温 中火 · 成丹率 62%'),
      text('**配方 · 回春丹**　灵草×3　成丹 1 枚'),
      text('**配方 · 聚气丹**　灵草×5 + 妖核×1　成丹 1 枚'),
      text('**当前材料** 灵草 320 · 妖核 4'),
      hint('成丹率随炼丹等级提升，失败返还一半材料。'),
      quote('🍊 橘子：火候比配方重要。'),
    ],
    [row(cmd('炼回春丹', '炼丹'), cmd('炼聚气丹', '炼丹'), cmd('面板', '面板'))],
  ),

  'card_travel.json': card(
    [
      title('游历'),
      subtitle('今日 0/3 次'),
      text('**青石镇**　安全　可能捡到灵草'),
      text('**落霞谷**　有战斗　可能遇到妖兽'),
      text('**古战场**　危险　可能捡到残破法宝'),
      divider(),
      hint('游历消耗体力，危险区域失败会损失部分灵石。'),
      quote('🍊 橘子：走得远，捡得多。'),
    ],
    [
      row(cmd('青石镇', '游历'), cmd('落霞谷', '游历'), cmd('古战场', '游历')),
      row(cmd('面板', '面板'), cmd('今日', '今日')),
    ],
  ),

  'card_quest.json': card(
    [
      title('任务'),
      list([
        '✅ 完成 3 次修炼',
        '▫️ 完成 1 次副本',
        '▫️ 游历 1 次',
        '▫️ 炼丹 1 次',
      ]),
      text('**完成任意三项** 可领 灵石 500 · 悟道页×1'),
      quote('🍊 橘子：做完再领，别浪费。'),
    ],
    [row(cmd('领奖励', '任务'), cmd('修炼', '修炼'), cmd('游历', '游历'))],
  ),
};

/** 把卡片对象转成打包用的文件条目。 */
export function cardFiles(cards) {
  return Object.entries(cards).map(([name, body]) => ({
    path: `data/${name}`,
    data: JSON.stringify(body, null, 2),
  }));
}
