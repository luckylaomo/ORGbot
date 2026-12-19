/// 纯 Dart ZIP 读取器（零依赖）。
///
/// 用途：导入插件包。ZIP 格式只用到很小的子集——中央目录 + 本地头 +
/// deflate/store，所以自己实现比引入 `archive` 依赖更可控，也避免为了
/// 一个功能拖进几十 KB 的包。
///
/// 解压用 `dart:io` 自带的 `ZLibDecoder`（raw 模式对应 deflate）。
/// 不支持：加密、zip64、分卷——插件包用不到。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class ZipEntry {
  final String path;
  final Uint8List bytes;

  const ZipEntry(this.path, this.bytes);

  String get text => utf8.decode(bytes, allowMalformed: true);

  /// 按 JSON 解析；失败返回 null 而不是抛异常，调用方决定怎么报错。
  Object? get json {
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }
}

class ZipArchive {
  final List<ZipEntry> entries;

  const ZipArchive(this.entries);

  bool get isEmpty => entries.isEmpty;

  List<String> get paths => entries.map((e) => e.path).toList();

  ZipEntry? operator [](String path) {
    for (final e in entries) {
      if (e.path == path) return e;
    }
    return null;
  }

  bool has(String path) => this[path] != null;

  /// 列出某个目录下的直接文件（不含子目录）。
  List<ZipEntry> inDir(String dir) {
    final prefix = dir.endsWith('/') ? dir : '$dir/';
    return entries.where((e) {
      if (!e.path.startsWith(prefix)) return false;
      return !e.path.substring(prefix.length).contains('/');
    }).toList();
  }
}

class ZipFormatException implements Exception {
  final String message;
  const ZipFormatException(this.message);
  @override
  String toString() => message;
}

/// 解析 zip 字节流。
ZipArchive readZip(Uint8List data) {
  final eocd = _findEocd(data);
  if (eocd < 0) throw const ZipFormatException('不是有效的 zip 文件（找不到目录结束记录）');

  final total = _u16(data, eocd + 10);
  var offset = _u32(data, eocd + 16);

  final entries = <ZipEntry>[];
  for (var i = 0; i < total; i++) {
    if (offset + 46 > data.length) break;
    if (_u32(data, offset) != 0x02014b50) break; // 中央目录签名

    final method = _u16(data, offset + 10);
    final compSize = _u32(data, offset + 20);
    final uncompSize = _u32(data, offset + 24);
    final nameLen = _u16(data, offset + 28);
    final extraLen = _u16(data, offset + 30);
    final commentLen = _u16(data, offset + 32);
    final localOffset = _u32(data, offset + 42);
    final name = utf8.decode(
      data.sublist(offset + 46, offset + 46 + nameLen),
      allowMalformed: true,
    );

    final bytes = _readLocal(data, localOffset, method, compSize, uncompSize);
    if (bytes != null && !name.endsWith('/')) {
      entries.add(ZipEntry(name, bytes));
    }
    offset += 46 + nameLen + extraLen + commentLen;
  }

  return ZipArchive(entries);
}

Uint8List? _readLocal(
  Uint8List data,
  int localOffset,
  int method,
  int compSize,
  int uncompSize,
) {
  if (localOffset + 30 > data.length) return null;
  if (_u32(data, localOffset) != 0x04034b50) return null; // 本地文件头签名
  final nameLen = _u16(data, localOffset + 26);
  final extraLen = _u16(data, localOffset + 28);
  final start = localOffset + 30 + nameLen + extraLen;
  final end = start + compSize;
  if (end > data.length) return null;

  final body = Uint8List.sublistView(data, start, end);
  if (method == 0) return body;
  if (method == 8) {
    try {
      final out = ZLibDecoder(raw: true).convert(body);
      return Uint8List.fromList(out);
    } catch (_) {
      return null;
    }
  }
  return null; // 其他压缩方式不支持
}

/// 从文件末尾往前找目录结束记录（可能带注释，所以不能只查最后 22 字节）。
int _findEocd(Uint8List data) {
  final minStart = data.length - 22 < 0 ? 0 : data.length - 22 - 0xffff;
  for (var i = data.length - 22; i >= minStart; i--) {
    if (_u32(data, i) == 0x06054b50) return i;
  }
  return -1;
}

int _u16(Uint8List b, int i) => b[i] | (b[i + 1] << 8);

int _u32(Uint8List b, int i) => b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24);
