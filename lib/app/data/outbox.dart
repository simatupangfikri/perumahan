import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'go_client.dart';

/// Only UUID-based operations with idempotent inserts are safe for automatic retry.
class Outbox {
  Outbox(this.api);
  final GoClient api;
  final pending = ValueNotifier<int>(0);
  final problem = ValueNotifier<String?>(null);
  bool _flushing = false;
  bool get flushing => _flushing;
  Future<void> _tail = Future.value();
  Future<T> _locked<T>(Future<T> Function() fn) {
    final result = _tail.then((_) => fn());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<List<RowData>> _read(String key) async =>
      (jsonDecode(await api.vault.read(key) ?? '[]') as List)
          .cast<RowData>()
          .toList();
  String get _key => 'outbox_${api.scope}';
  Future<void> _write(String key, List<RowData> rows) async {
    await api.vault.write(key, rows.isEmpty ? null : jsonEncode(rows));
    if (api.signedIn && key == _key) pending.value = rows.length;
  }

  Future<List<RowData>> list() async {
    if (!api.signedIn) return [];
    // Capture the session before waiting for the storage lock.
    final gen = api.generation;
    final key = _key;
    return _locked(() async {
      if (gen != api.generation) return <RowData>[];
      final rows = await _read(key);
      if (gen != api.generation) return <RowData>[];
      pending.value = rows.length;
      return rows;
    });
  }

  void reset() {
    pending.value = 0;
    problem.value = null;
  }

  Future<void> remove(String id) {
    final key = _key;
    return _locked(() async {
      final rows = await _read(key);
      rows.removeWhere((r) => r['body']['id'] == id);
      await _write(key, rows);
      if (rows.isEmpty) problem.value = null;
    });
  }

  Future<bool> send(String estate, String topic, RowData body) async {
    if (!{'reports', 'posts', 'visits'}.contains(topic) ||
        body['id'] is! String) {
      throw ArgumentError('Operasi tidak mendukung antrean.');
    }
    final key = _key;
    final gen = api.generation;
    try {
      await api.post('${estatePath(estate)}/$topic', body);
      return true;
    } on Offline {
      if (gen != api.generation) throw const ApiError('Sesi telah berubah.');
      await _locked(() async {
        final rows = await _read(key);
        if (rows.any((r) => r['body']['id'] == body['id'])) return;
        if (rows.length >= 50) {
          throw const ApiError('Antrean penuh. Sinkronkan kiriman sebelumnya.');
        }
        rows.add({'estate': estate, 'topic': topic, 'body': body});
        await _write(key, rows);
      });
      return false;
    }
  }

  Future<void> flush() async {
    if (_flushing || !api.signedIn) return;
    final key = _key;
    _flushing = true;
    final gen = api.generation;
    try {
      problem.value = null;
      for (final row in await list()) {
        if (gen != api.generation) return;
        final topic = row['topic'];
        if (!{'reports', 'posts', 'visits'}.contains(topic)) continue;
        try {
          await api.post('${estatePath(row['estate'])}/$topic', row['body']);
          if (gen != api.generation) return;
          await remove(row['body']['id']);
        } on Offline {
          return;
        } on ApiError catch (e) {
          if (gen != api.generation) return;
          await _locked(() async {
            final rows = await _read(key);
            for (final item in rows) {
              if (item['body']['id'] == row['body']['id']) {
                item['problem'] = e.message;
              }
            }
            await _write(key, rows);
          });
          if (gen != api.generation) return;
          problem.value = e.message;
          if (e.status >= 500 || e.status == 429) return;
        }
      }
    } finally {
      _flushing = false;
    }
  }
}
