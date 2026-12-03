import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'api.dart';
import 'match_model.dart';

/// One live connection to a match. Keeps the newest snapshot and a synced server clock.
class LiveMatch extends ChangeNotifier {
  LiveMatch({this.matchId, this.code, this.role = 'spectator'});

  final String? matchId;
  final String? code;
  String role;
  Snap? snap;
  String? error;
  bool connected = false;

  io.Socket? _s;
  int _offset = 0; // serverTime - localTime
  int rtt = 0;
  bool _disposed = false;
  final _results = StreamController<J>.broadcast();

  /// Fires once for every new ball result (for highlight animations).
  Stream<J> get results => _results.stream;
  String? _lastResultId;

  int get serverNow => DateTime.now().millisecondsSinceEpoch + _offset;

  Future<void> start() async {
    // First paint from REST so the screen is never empty.
    try {
      if (matchId != null && Api.i.signedIn) {
        final r = await Api.i.match(matchId!);
        role = (r['me'] as J?)?['role'] as String? ?? role;
        _apply(r, initial: true);
      } else if (code != null) {
        _apply(await Api.i.watch(code!), initial: true);
      }
    } on ApiException catch (e) {
      error = e.message;
      notifyListeners();
    }
    _connect();
  }

  void _connect() {
    final s = io.io(
      apiBase,
      // forceNew: every screen gets its own connection (the package otherwise shares one per URL).
      io.OptionBuilder().setTransports(['websocket']).disableAutoConnect().enableForceNew().enableReconnection().build(),
    );
    _s = s;
    s.onConnect((_) async {
      connected = true;
      notifyListeners();
      await _syncClock();
      if (Api.i.token != null) {
        await s.emitWithAckAsync('auth', Api.i.token);
      }
      final ack = await s.emitWithAckAsync('watch', {'matchId': ?(matchId ?? snap?.id), if (matchId == null && snap == null) 'code': code});
      if (ack is Map && ack['ok'] == false) {
        error = ack['error'] as String?;
        notifyListeners();
      }
    });
    s.onDisconnect((_) {
      connected = false;
      if (!_disposed) notifyListeners();
    });
    s.on('state', (data) {
      if (data is Map) _apply(Map<String, dynamic>.from(data));
    });
    s.connect();
  }

  Future<void> _syncClock() async {
    // Three quick pings; keep the one with the lowest round trip.
    var best = 1 << 30;
    for (var k = 0; k < 3; k++) {
      final t0 = DateTime.now().millisecondsSinceEpoch;
      try {
        final server = await _s!.emitWithAckAsync('time', 0).timeout(const Duration(seconds: 3));
        final t1 = DateTime.now().millisecondsSinceEpoch;
        final r = t1 - t0;
        if (r < best && server is num) {
          best = r;
          rtt = r;
          _offset = server.toInt() - (t0 + r ~/ 2);
        }
      } catch (_) {}
    }
  }

  void _apply(J data, {bool initial = false}) {
    if (_disposed) return;
    final next = Snap(data, myRole: role, myUserId: Api.i.user?.id);
    if (snap != null && next.id == snap!.id && next.revision < snap!.revision) return; // stale
    if (initial && _offset == 0 && next.serverNow > 0) {
      _offset = next.serverNow - DateTime.now().millisecondsSinceEpoch;
    }
    snap = next;
    error = null;
    final lr = next.lastResult;
    final lrId = lr?['id'] as String?;
    if (lrId != null && lrId != _lastResultId) {
      final firstLoad = _lastResultId == null && initial;
      _lastResultId = lrId;
      if (!firstLoad && next.phase == 'result') _results.add(lr!);
    }
    notifyListeners();
  }

  /// Reload with a fresh REST snapshot (also refreshes my role).
  Future<void> refresh() async {
    if (matchId == null) return;
    final r = await Api.i.match(matchId!);
    role = (r['me'] as J?)?['role'] as String? ?? role;
    _apply(r);
  }

  /// Run an umpire/lobby action and apply the snapshot it returns.
  Future<void> act(String name, [Map<String, dynamic>? body]) async {
    final id = snap?.id ?? matchId!;
    final r = await Api.i.action(id, name, body);
    if (r is Map<String, dynamic> && r['revision'] != null) {
      role = (r['me'] as J?)?['role'] as String? ?? role;
      _apply(r);
    }
  }

  Future<void> bowl(String kind, String line, String length) => Api.i.action(snap!.id, 'bowl', {'kind': kind, 'line': line, 'length': length});

  Future<void> swing(String shot) => Api.i.action(snap!.id, 'swing', {'shot': shot, 'clientTs': serverNow, 'rtt': rtt});

  @override
  void dispose() {
    _disposed = true;
    _results.close();
    _s?.dispose();
    super.dispose();
  }
}
