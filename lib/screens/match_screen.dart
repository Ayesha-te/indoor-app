import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../live.dart';
import '../match_model.dart';
import '../theme.dart';
import 'lobby_view.dart';
import 'player_view.dart';
import 'umpire_view.dart';
import 'watch_screen.dart';

/// Opens one match and shows the right screen for who you are in it.
class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key, required this.matchId});
  final String matchId;
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  late final LiveMatch live = LiveMatch(matchId: widget.matchId)..start();

  @override
  void dispose() {
    live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: live,
      builder: (context, _) {
        final s = live.snap;
        Widget body;
        if (s == null) {
          body = Center(
            child: live.error != null ? Text(live.error!, style: T.body(15, color: C.red)) : const CircularProgressIndicator(),
          );
          return Scaffold(
            appBar: AppBar(),
            body: Backdrop(child: body),
          );
        }
        if (s.stage == 'setup') return LobbyView(live: live);
        return switch (live.role) {
          'umpire' => UmpireView(live: live),
          'player' => PlayerView(live: live),
          _ => AudienceView(live: live),
        };
      },
    );
  }
}

/// Link someone can open to watch, e.g. https://game.example.com/#/watch/ABC123
String shareLink(String kind, String code) {
  const web = String.fromEnvironment('WEB_URL');
  final base = web.isNotEmpty ? web : (kIsWeb ? Uri.base.origin : apiBase);
  return '$base/#/$kind/$code';
}

class ShareLinks extends StatelessWidget {
  const ShareLinks({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String title, String kind) {
      final link = shareLink(kind, code);
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () {
            Clipboard.setData(ClipboardData(text: link));
            toast(context, '$title link copied');
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 18, color: C.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.body(13.5, w: FontWeight.w600)),
                      Text(
                        link,
                        overflow: TextOverflow.ellipsis,
                        style: T.body(11.5, color: C.faint),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.copy_rounded, size: 16, color: C.muted),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [row(Icons.people_alt_outlined, 'Audience screen', 'watch'), row(Icons.live_tv_rounded, 'Broadcast screen (for streaming)', 'broadcast')],
    );
  }
}

/// Scorecard sheet, used by every role.
void showScorecard(BuildContext context, Snap s) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (_, ctrl) => ListView(
        controller: ctrl,
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 14),
          Text('Scorecard', style: T.display(24)),
          const SizedBox(height: 14),
          Scorecard(s),
        ],
      ),
    ),
  );
}

class Scorecard extends StatelessWidget {
  const Scorecard(this.s, {super.key});
  final Snap s;
  @override
  Widget build(BuildContext context) {
    if (s.innings.isEmpty) return Text('No balls bowled yet.', style: T.body(14, color: C.muted));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < s.innings.length; i++) ...[_InningsCard(s, i), const SizedBox(height: 14)],
      ],
    );
  }
}

class _InningsCard extends StatelessWidget {
  const _InningsCard(this.s, this.i);
  final Snap s;
  final int i;
  @override
  Widget build(BuildContext context) {
    final sc = s.scorecard[i];
    final bt = (sc['battingTeam'] as num).toInt();
    final skinTotals = ((sc['skinTotals'] as List?) ?? []).map((e) => e == null ? 0 : (e as num).toInt()).toList();
    TextStyle h = T.label();
    Widget head(List<String> cols) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(cols[0], style: h)),
          for (final c in cols.skip(1))
            SizedBox(
              width: 44,
              child: Text(c, textAlign: TextAlign.right, style: h),
            ),
        ],
      ),
    );
    Widget line(String name, List<String> vals, {bool bot = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(name, overflow: TextOverflow.ellipsis, style: T.body(14)),
                ),
                if (bot) ...[const SizedBox(width: 6), const Icon(Icons.smart_toy_outlined, size: 13, color: C.faint)],
              ],
            ),
          ),
          for (final v in vals)
            SizedBox(
              width: 44,
              child: Text(
                v,
                textAlign: TextAlign.right,
                style: T.display(15, w: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.teamName(bt), style: T.body(16, w: FontWeight.w700)),
              ),
              Text('${sc['total']}', style: T.display(26, color: C.primary)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [for (var k = 0; k < skinTotals.length; k++) Pill('Skin ${k + 1}: ${skinTotals[k]}', color: C.sky)]),
          const SizedBox(height: 14),
          head(['BATTING', 'R', 'B', 'OUT']),
          for (final p in s.players(bt))
            if (((sc['batting'] as J?) ?? {}).containsKey(p.id))
              line(p.name, ['${s.bat(p.id, i).runs}', '${s.bat(p.id, i).balls}', '${s.bat(p.id, i).outs}'], bot: p.bot),
          const SizedBox(height: 12),
          head(['BOWLING', 'O', 'R', 'W']),
          for (final p in s.players(1 - bt))
            if (((sc['bowling'] as J?) ?? {}).containsKey(p.id))
              line(p.name, [s.bowl(p.id, i).overs, '${s.bowl(p.id, i).conceded}', '${s.bowl(p.id, i).wickets}'], bot: p.bot),
        ],
      ),
    );
  }
}

/// Top bar used inside live match screens.
class MatchTopBar extends StatelessWidget {
  const MatchTopBar({super.key, required this.live, required this.title, this.actions = const []});
  final LiveMatch live;
  final String title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
      child: Row(
        children: [
          IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(16, w: FontWeight.w700),
                ),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: live.connected ? C.primary : C.red),
                    ),
                    const SizedBox(width: 6),
                    Text(live.connected ? 'Connected · code ${live.snap?.code ?? ''}' : 'Reconnecting…', style: T.body(11.5, color: C.muted)),
                  ],
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
