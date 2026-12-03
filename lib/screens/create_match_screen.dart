import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import 'match_screen.dart';

class CreateMatchScreen extends StatefulWidget {
  const CreateMatchScreen({super.key});
  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  final name = TextEditingController(text: 'Friday Night Cricket');
  final teamA = TextEditingController(text: 'Thunder');
  final teamB = TextEditingController(text: 'Strikers');
  int skins = 4, oversPerSkin = 4, oversPerPlayer = 2;
  bool autoplay = true;
  bool busy = false;

  int get needed {
    final a = 2 * skins;
    final b = ((skins * oversPerSkin) / oversPerPlayer).ceil();
    return [a, b, 2].reduce((x, y) => x > y ? x : y);
  }

  void preset(int s, int o, int p) => setState(() {
    skins = s;
    oversPerSkin = o;
    oversPerPlayer = p;
  });

  Future<void> create() async {
    setState(() => busy = true);
    try {
      final m = await Api.i.createMatch({
        'name': name.text,
        'teamAName': teamA.text,
        'teamBName': teamB.text,
        'skins': skins,
        'oversPerSkin': oversPerSkin,
        'oversPerPlayer': oversPerPlayer,
        'autoplay': autoplay,
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MatchScreen(matchId: m['id'] as String)));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create match')),
      body: Backdrop(
        glow: C.gold,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                Text('You will be the organiser and umpire of this match. Players join with the code you get next.', style: T.body(14, color: C.muted)),
                const SizedBox(height: 18),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Match name', prefixIcon: Icon(Icons.emoji_events_outlined)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: teamA,
                        decoration: const InputDecoration(labelText: 'Team A'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: teamB,
                        decoration: const InputDecoration(labelText: 'Team B'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text('Format', style: T.label()),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Preset('Quick 1v1', '1 skin · 1 over', skins == 1 && oversPerSkin == 1 && oversPerPlayer == 1, () => preset(1, 1, 1)),
                    _Preset('Short', '2 skins · 2 overs', skins == 2 && oversPerSkin == 2 && oversPerPlayer == 2, () => preset(2, 2, 2)),
                    _Preset('Standard', '4 skins · 4 overs', skins == 4 && oversPerSkin == 4 && oversPerPlayer == 2, () => preset(4, 4, 2)),
                  ],
                ),
                const SizedBox(height: 14),
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Column(
                    children: [
                      _Stepper('Skins per innings', 'A skin is a block of overs with one batting pair', skins, 1, 6, (v) => setState(() => skins = v)),
                      const Divider(height: 1),
                      _Stepper('Overs per skin', '6 balls each', oversPerSkin, 1, 10, (v) => setState(() => oversPerSkin = v)),
                      const Divider(height: 1),
                      _Stepper('Overs per bowler', 'Most overs one player may bowl', oversPerPlayer, 1, 6, (v) => setState(() => oversPerPlayer = v)),
                      const Divider(height: 1),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: autoplay,
                        activeThumbColor: C.primary,
                        onChanged: (v) => setState(() => autoplay = v),
                        title: Text('Automatic play', style: T.body(15, w: FontWeight.w600)),
                        subtitle: Text(
                          autoplay ? 'Players bowl and bat on their phones' : 'Umpire scores every ball by hand',
                          style: T.body(12.5, color: C.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Panel(
                  color: C.gold.withValues(alpha: 0.08),
                  border: C.gold.withValues(alpha: 0.3),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.groups_2_outlined, color: C.gold),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Each team needs $needed players. Empty spots can be filled with computer players.', style: T.body(13, color: C.text)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                PrimaryButton(label: 'Create match', icon: Icons.arrow_forward_rounded, busy: busy, onTap: create),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Preset extends StatelessWidget {
  const _Preset(this.title, this.sub, this.selected, this.onTap);
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? C.primary.withValues(alpha: 0.14) : C.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: selected ? C.primary : C.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: T.body(14, color: selected ? C.primary : C.text, w: FontWeight.w700),
          ),
          Text(sub, style: T.body(11.5, color: C.muted)),
        ],
      ),
    ),
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper(this.title, this.sub, this.value, this.min, this.max, this.onChange);
  final String title, sub;
  final int value, min, max;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, bool on, int v) => IconButton.filledTonal(
      onPressed: on ? () => onChange(v) : null,
      icon: Icon(i, size: 18),
      style: IconButton.styleFrom(backgroundColor: C.surface2, foregroundColor: C.text, disabledBackgroundColor: C.bg),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: T.body(15, w: FontWeight.w600)),
                Text(sub, style: T.body(12.5, color: C.muted)),
              ],
            ),
          ),
          btn(Icons.remove_rounded, value > min, value - 1),
          SizedBox(
            width: 38,
            child: Text('$value', textAlign: TextAlign.center, style: T.display(22)),
          ),
          btn(Icons.add_rounded, value < max, value + 1),
        ],
      ),
    );
  }
}
