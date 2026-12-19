/// 市场页：从 GitHub 索引拉取插件列表，支持分页懒加载。
///
/// 数据源是可替换的：默认读仓库里的 registry.json，后续接自建服务器
/// 只要换 [MarketSource]，页面代码不动。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../org/theme.dart';
import '../../org/ui.dart';

/// 市场里的一条插件条目。
class MarketEntry {
  final String id;
  final String name;
  final String version;
  final String author;
  final String description;
  final List<String> tags;
  final String? downloadUrl;
  final int? sizeKb;

  const MarketEntry({
    required this.id,
    required this.name,
    required this.version,
    this.author = '',
    this.description = '',
    this.tags = const <String>[],
    this.downloadUrl,
    this.sizeKb,
  });

  factory MarketEntry.fromJson(Map<String, dynamic> j) => MarketEntry(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        version: (j['version'] as String?) ?? '0.0.0',
        author: (j['author'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        tags: (j['tags'] as List?)?.whereType<String>().toList() ?? const <String>[],
        downloadUrl: j['download'] as String? ?? j['url'] as String?,
        sizeKb: (j['sizeKb'] as num?)?.toInt(),
      );
}

/// 市场数据源。预留接口：以后换成 HTTP 服务器只实现这个类。
abstract class MarketSource {
  String get label;
  Future<List<MarketEntry>> fetch();
}

/// 从 GitHub raw 拉索引。
class GitHubRegistrySource implements MarketSource {
  final String indexUrl;
  @override
  final String label;

  const GitHubRegistrySource({required this.indexUrl, this.label = 'GitHub 官方源'});

  @override
  Future<List<MarketEntry>> fetch() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(Uri.parse(indexUrl));
      req.headers.set('User-Agent', 'ORG-bot');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      final list = decoded is Map ? (decoded['plugins'] as List?) : decoded as List?;
      if (list == null) return <MarketEntry>[];
      return list
          .whereType<Map>()
          .map((e) => MarketEntry.fromJson(e.cast<String, dynamic>()))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } finally {
      client.close(force: true);
    }
  }
}

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  /// 默认源指向仓库里的 registry.json；服务器接入后在此替换即可。
  MarketSource _source = const GitHubRegistrySource(
    indexUrl:
        'https://raw.githubusercontent.com/luckylaomo/changsheng-studio/main/registry.json',
  );

  bool _loading = true;
  String? _error;
  List<MarketEntry> _entries = <MarketEntry>[];
  String _query = '';
  String _category = '全部';
  static const int _pageSize = 20;
  int _visible = _pageSize;

  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// 滚动到距底部 300px 时加载下一页。
  void _onScroll() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (_scroll.position.pixels >= max - 300) {
      final filtered = _filtered.length;
      if (_visible < filtered) {
        setState(() => _visible = (_visible + _pageSize).clamp(0, filtered));
      }
    }
  }

  List<MarketEntry> get _filtered {
    var list = _entries;
    if (_category != '全部') {
      list = list.where((e) => e.tags.contains(_category)).toList();
    }
    if (_query.isNotEmpty) {
      list = list
          .where((e) =>
              e.name.contains(_query) ||
              e.description.contains(_query) ||
              e.id.toLowerCase().contains(_query.toLowerCase()))
          .toList();
    }
    return list;
  }

  List<String> get _categories {
    final set = <String>{'全部'};
    for (final e in _entries) {
      for (final t in e.tags) {
        set.add(t);
      }
    }
    return set.take(8).toList();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _source.fetch();
      if (!mounted) return;
      setState(() {
        _entries = list;
        _visible = _pageSize;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '拉取失败：$err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('市场'),
        actions: <Widget>[
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const ListSkeleton(count: 5)
          : _error != null
              ? _errorView()
              : _body(),
    );
  }

  Widget _errorView() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(D.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.cloud_off, size: 36, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: D.s3),
            Text('市场暂时连不上', style: theme.textTheme.titleMedium),
            const SizedBox(height: D.s2),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: D.s4),
            FilledButton.tonal(onPressed: _load, child: const Text('重试')),
            const SizedBox(height: D.s2),
            Text(
              '索引地址：${_source.label}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final list = _filtered;
    if (_entries.isEmpty) {
      return const EmptyView(
        icon: Icons.storefront_outlined,
        title: '市场上还没有插件',
        message: '索引为空，或还没有人发布。',
      );
    }
    final shown = list.take(_visible).toList();

    return CustomScrollView(
      controller: _scroll,
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.s2),
            child: TextField(
              decoration: const InputDecoration(
                hintText: '搜索插件',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
              ),
              onChanged: (v) => setState(() {
                _query = v;
                _visible = _pageSize;
              }),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: D.pageInset),
            child: Row(
              children: _categories
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(right: D.s2),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: _category == c,
                          onSelected: (_) => setState(() {
                            _category = c;
                            _visible = _pageSize;
                          }),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ),
        SliverList.separated(
          itemCount: shown.length,
          separatorBuilder: (_, __) => const SizedBox(height: D.s2),
          itemBuilder: (_, i) => Padding(
            padding: EdgeInsets.fromLTRB(
              D.pageInset,
              i == 0 ? D.s3 : 0,
              D.pageInset,
              0,
            ),
            child: StaggerIn(index: i, child: _MarketCard(entry: shown[i])),
          ),
        ),
        if (_visible < list.length)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: D.s4),
              child: Center(child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: D.bottomSpace)),
      ],
    );
  }
}

class _MarketCard extends StatelessWidget {
  final MarketEntry entry;

  const _MarketCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                entry.name.isEmpty ? '?' : entry.name.substring(0, 1),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: D.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          entry.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: D.s2),
                      Tag('v${entry.version}'),
                    ],
                  ),
                  if (entry.description.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      entry.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: D.s2),
                  Row(
                    children: <Widget>[
                      if (entry.author.isNotEmpty)
                        Text(
                          entry.author,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      const Spacer(),
                      if (entry.sizeKb != null)
                        Text(
                          '${entry.sizeKb} KB',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
