// Read-only helpers over the match snapshot JSON the backend sends.

typedef J = Map<String, dynamic>;

class Player {
  Player(this.j, this.team);
  final J j;
  final int team;
  String get id => j['id'] as String;
  String get name => j['name'] as String? ?? 'Player';
  String? get userId => j['userId'] as String?;
  bool get bot => j['bot'] == true;
  String get skill => j['skill'] as String? ?? 'normal';
  String get initials {
    final parts = name.replaceFirst('Bot ', '').trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }
}

class BatLine {
  BatLine(this.runs, this.balls, this.outs);
  final int runs, balls, outs;
}

class BowlLine {
  BowlLine(this.legalBalls, this.conceded, this.wickets);
  final int legalBalls, conceded, wickets;
  String get overs => '${legalBalls ~/ 6}.${legalBalls % 6}';
}

class Snap {
  Snap(this.j, {this.myRole = 'spectator', this.myUserId});
  final J j;
  final String myRole; // umpire | player | spectator
  final String? myUserId;

  Snap withRole(String role, String? uid) => Snap(j, myRole: role, myUserId: uid);

  String get id => j['id'] as String;
  String get code => j['code'] as String? ?? '';
  String get name => j['name'] as String? ?? 'Match';
  String get stage => j['stage'] as String? ?? 'setup';
  int get revision => (j['revision'] as num?)?.toInt() ?? 0;
  int get serverNow => (j['serverNow'] as num?)?.toInt() ?? 0;
  String get umpireName => j['umpireName'] as String? ?? 'Umpire';
  String get umpireId => j['umpireId'] as String? ?? '';
  int get skins => (j['skins'] as num?)?.toInt() ?? 4;
  int get oversPerSkin => (j['oversPerSkin'] as num?)?.toInt() ?? 4;
  int get oversPerPlayer => (j['oversPerPlayer'] as num?)?.toInt() ?? 2;
  int get required => (j['required'] as num?)?.toInt() ?? 2;
  int get currentIdx => (j['current'] as num?)?.toInt() ?? 0;
  String? get result => (j['view'] as J?)?['result'] as String? ?? j['result'] as String?;
  String get lastEventLabel => (j['lastEvent'] as J?)?['label'] as String? ?? '';
  int get tossWinner => (j['tossWinner'] as num?)?.toInt() ?? 0;
  String get tossDecision => j['tossDecision'] as String? ?? 'bat';

  J get game => (j['game'] as J?) ?? const {};
  String get phase => game['phase'] as String? ?? 'lobby';
  bool get paused => game['paused'] == true;
  bool get autoplay => game['autoplay'] != false;
  J? get ball => game['ball'] as J?;
  J? get lastResult => game['lastResult'] as J?;
  int? get breakUntil => (game['breakUntil'] as num?)?.toInt();
  int? get turnDeadline => (game['turnDeadline'] as num?)?.toInt();

  List<J> get teamsJ => (j['teams'] as List).cast<J>();
  String teamName(int i) => teamsJ[i]['name'] as String? ?? 'Team ${i + 1}';
  String teamShort(int i) {
    final s = teamsJ[i]['short'] as String? ?? '';
    if (s.length >= 2) return s;
    final n = teamName(i).replaceAll(RegExp(r'\s+'), '');
    return n.substring(0, n.length < 3 ? n.length : 3).toUpperCase();
  }

  List<Player> players(int team) => ((teamsJ[team]['players'] as List?) ?? []).cast<J>().map((p) => Player(p, team)).toList();

  Player? player(String? id) {
    if (id == null) return null;
    for (var t = 0; t < 2; t++) {
      for (final p in players(t)) {
        if (p.id == id) return p;
      }
    }
    return null;
  }

  Player? get me {
    if (myUserId == null) return null;
    for (var t = 0; t < 2; t++) {
      for (final p in players(t)) {
        if (p.userId == myUserId) return p;
      }
    }
    return null;
  }

  List<J> get innings => ((j['innings'] as List?) ?? []).cast<J>();
  J? get inn => innings.isEmpty ? null : innings[currentIdx.clamp(0, innings.length - 1)];
  J get view => (j['view'] as J?) ?? const {};
  J? get cur => view['current'] as J?;

  List<int> get scores => ((view['scores'] as List?) ?? [0, 0]).map((e) => (e as num).toInt()).toList();
  List<int> get skinsWon => ((view['skinsWon'] as List?) ?? [0, 0]).map((e) => (e as num).toInt()).toList();
  int get battingTeam => (cur?['battingTeam'] as num?)?.toInt() ?? (inn?['battingTeam'] as num?)?.toInt() ?? 0;
  int get bowlingTeam => battingTeam == 0 ? 1 : 0;
  int get total => (cur?['total'] as num?)?.toInt() ?? 0;
  int get skin => (cur?['skin'] as num?)?.toInt() ?? 0;
  int get over => (cur?['over'] as num?)?.toInt() ?? 0;
  int get ballsLeft => (cur?['ballsLeft'] as num?)?.toInt() ?? 6;
  List<J> get thisOver => ((cur?['thisOver'] as List?) ?? []).cast<J>();
  List<int> get skinTotals => ((cur?['skinTotals'] as List?) ?? []).map((e) => e == null ? 0 : (e as num).toInt()).toList();
  J? get target => view['target'] as J?;

  /// Legal balls bowled in the current innings.
  int get legalBalls => (inn?['balls'] as List? ?? []).where((b) => (b as J)['legal'] == true).length;
  int get totalOvers => skins * oversPerSkin;
  String get oversText => '${legalBalls ~/ 6}.${legalBalls % 6}';
  double get runRate => legalBalls == 0 ? 0 : total / (legalBalls / 6);
  int get wickets => (inn?['balls'] as List? ?? []).where((b) => (b as J)['kind'] == 'dismissal').length;

  String? get strikerId => inn?['strikerId'] as String?;
  String? get nonStrikerId => inn?['nonStrikerId'] as String?;
  String? get bowlerId => inn?['bowlerId'] as String?;

  List<J> get scorecard => ((view['scorecard'] as List?) ?? []).cast<J>();
  BatLine bat(String? playerId, [int? inningsIdx]) {
    final sc = scorecard.isEmpty ? null : scorecard[(inningsIdx ?? currentIdx).clamp(0, scorecard.length - 1)];
    final b = (sc?['batting'] as J?)?[playerId] as J?;
    return BatLine((b?['runs'] as num?)?.toInt() ?? 0, (b?['balls'] as num?)?.toInt() ?? 0, (b?['dismissals'] as num?)?.toInt() ?? 0);
  }

  BowlLine bowl(String? playerId, [int? inningsIdx]) {
    final sc = scorecard.isEmpty ? null : scorecard[(inningsIdx ?? currentIdx).clamp(0, scorecard.length - 1)];
    final b = (sc?['bowling'] as J?)?[playerId] as J?;
    return BowlLine((b?['legalBalls'] as num?)?.toInt() ?? 0, (b?['conceded'] as num?)?.toInt() ?? 0, (b?['wickets'] as num?)?.toInt() ?? 0);
  }

  bool get isLive => stage != 'setup' && stage != 'complete';
  bool get isDone => stage == 'complete';
}

String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

String phaseLabel(Snap s) {
  switch (s.phase) {
    case 'lobby':
      return 'Waiting for players';
    case 'toss':
      return 'The toss';
    case 'waiting_bowler':
      return 'Bowler is getting ready';
    case 'in_flight':
      return 'Ball in the air';
    case 'result':
      return s.lastResult?['headline'] as String? ?? 'Result';
    case 'over_break':
      return 'End of the over';
    case 'skin_break':
      return 'End of the skin · new batters';
    case 'innings_break':
      return 'Innings break';
    case 'paused':
      return 'Paused by the umpire';
    case 'manual':
      return 'Umpire scoring by hand';
    case 'complete':
      return 'Match over';
    default:
      return s.phase;
  }
}

/// Short text + colour category for a ball chip.
({String text, String kind}) ballChip(J b) {
  final code = b['code'] as String? ?? '';
  final kind = b['kind'] as String? ?? 'run';
  if (kind == 'reball') return (text: 'EB', kind: 'reball');
  if (kind == 'dismissal') return (text: 'W', kind: 'wicket');
  if (kind == 'extra') {
    final extraRuns = ((b['value'] as num?)?.toInt() ?? 2) - 2;
    final t = code == 'N' || code == 'V' ? 'nb' : 'wd';
    return (text: extraRuns > 0 ? '$t+$extraRuns' : t, kind: 'extra');
  }
  if (code == '4') return (text: '4', kind: 'four');
  if (code == '6') return (text: '6', kind: 'six');
  if (code == '0') return (text: '•', kind: 'dot');
  return (text: code, kind: 'run');
}
