import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'go_client.dart';
import 'outbox.dart';
import 'push_service.dart';

class Changes {
  const Changes(this.events, {this.reset = false});
  final List<RowData> events;
  final bool reset;

  bool affects(String topic, [String? estate]) =>
      reset ||
      events.any(
        (e) =>
            (estate == null || e['estate_id'] == estate) && e['topic'] == topic,
      );
  bool priorities(String estate) =>
      affects('access', estate) ||
      events.any((e) => e['estate_id'] == estate && const {
        'finance', 'dues', 'reports', 'maintenance', 'reservations', 'emergencies',
        'visits', 'shifts'
      }.contains(e['topic']));

  bool inbox(String estate) =>
      priorities(estate) || affects('inbox', estate) ||
      events.any((e) =>
          e['estate_id'] == estate &&
          (e['message'] != '' ||
              const {'bulletins', 'vehicles', 'posts'}
                  .contains(e['topic'])));
}

class LiveSync {
  LiveSync(this.api)
      : outbox = Outbox(api),
        push = PushService(api);
  final PushService push;
  final GoClient api;
  final Outbox outbox;
  final connected = ValueNotifier(false);
  final alerts = ValueNotifier(false);
  static const _channel = MethodChannel('perumahan/notifications');
  final _changes = StreamController<Changes>.broadcast();
  Stream<Changes> get updates => _changes.stream;
  http.Client? _client;
  Timer? _retry;
  Timer? _send;
  int _run = 0;
  int _failures = 0;
  bool _closed = false;

  void start() {
    if (_closed || !api.signedIn) return;
    _stop();
    _failures = 0;
    _send = Timer.periodic(const Duration(seconds: 20), (_) {
      if (outbox.pending.value > 0 && outbox.problem.value == null) {
        unawaited(retryPending());
      }
    });
    unawaited(push.restore());
    unawaited(_listen(_run, api.generation));
  }

  void _stop() {
    _run++;
    _client?.close();
    _client = null;
    _retry?.cancel();
    _send?.cancel();
    connected.value = false;
  }

  void signOut() {
    _stop();
    push.signOut();
    outbox.reset();
    alerts.value = false;
    unawaited(_native('clear'));
  }

  Future<void> dispose() async {
    _closed = true;
    _stop();
    await _changes.close();
  }

  Future<bool> _native(String method, [RowData? body]) async {
    try {
      return await _channel.invokeMethod<bool>(method, body) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> toggleAlerts() async {
    final gen = api.generation;
    final key = 'alerts_${api.scope}';
    final enabled = !alerts.value && await _native('enable');
    if (gen != api.generation) return false;
    await api.vault.write(key, enabled ? '1' : null);
    if (gen == api.generation) alerts.value = enabled;
    if (!enabled) await _native('clear');
    return enabled;
  }

  Future<void> retryPending() async {
    final gen = api.generation;
    try {
      await outbox.flush();
    } catch (_) {
      if (gen == api.generation) {
        outbox.problem.value = 'Antrean belum bisa disinkronkan.';
      }
    }
  }

  Future<void> _listen(int run, int generation) async {
    bool active() =>
        run == _run && generation == api.generation && api.signedIn;
    if (!active()) return;
    final client = _client = api.streamClient();
    final key = 'cursor_${api.scope}';
    try {
      final pref = await api.vault.read('alerts_${api.scope}');
      if (!active()) return;
      alerts.value = pref == '1';
      int? cursor = int.tryParse(await api.vault.read(key) ?? '');
      if (!active()) return;
      await outbox.list();
      if (!active()) return;
      final request = http.Request('GET', api.url('/events'))
        ..followRedirects = false
        ..headers.addAll(api.headers)
        ..headers['Accept'] = 'text/event-stream';
      if (cursor != null) request.headers['Last-Event-ID'] = cursor.toString();
      final response =
          await client.send(request).timeout(const Duration(seconds: 15));
      if (!active()) return;
      if (response.statusCode == 401) {
        await api.clear();
        return;
      }
      if (response.statusCode != 200) throw const Offline();
      bool first = true;
      await for (final line in response.stream
          .timeout(const Duration(seconds: 32))
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (!active()) return;
        if (!line.startsWith('data:')) continue;
        final batch = jsonDecode(line.substring(5)) as RowData;
        final int next = batch['cursor'];
        final reset = batch['reset'] == true;
        final previous = cursor ?? -1;
        final events = (batch['events'] as List)
            .cast<RowData>()
            .where((e) => reset || e['id'] > previous)
            .toList();
        if (!reset && next < previous) throw const FormatException();
        if (first) {
          connected.value = true;
          _failures = 0;
          unawaited(retryPending());
        }
        if (first || reset || events.isNotEmpty) {
          _changes.add(Changes(events, reset: first || reset));
        }
        first = false;
        if (next != cursor) await api.vault.write(key, next.toString());
        cursor = next;
        if (!active()) return;
        final messages = events.where((e) => e['message'] != '').toList();
        if (alerts.value &&
            !push.enabled.value &&
            !push.busy.value &&
            messages.isNotEmpty) {
          await _native('show', {
            'id': messages.last['id'],
            'message': messages.length == 1
                ? messages.single['message']
                : '${messages.length} notifikasi baru',
          });
        }
      }
    } catch (_) {
      // Reconnect from the last durable cursor after disconnect or heartbeat timeout.
    } finally {
      client.close();
      if (active()) {
        connected.value = false;
        final delay = min(30, 1 << min(_failures++, 5));
        _retry = Timer(
          Duration(seconds: delay),
          () => _listen(run, generation),
        );
      }
    }
  }
}
