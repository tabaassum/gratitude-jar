// Gratitude Jar — a small, creative Flutter app.
// Write one good thing from your day, pick a mood colour,
// and it drops into a glass jar as a glowing marble.
// Tap a marble to read it, or shake the jar for a random memory.

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const GratitudeApp());
}

// ---------------------------------------------------------------------------
// Colours and moods
// ---------------------------------------------------------------------------

const Color kBgTop = Color(0xFF3D2B63);
const Color kBgBottom = Color(0xFF1B1530);
const Color kInk = Color(0xFFF6EFE4);
const Color kMuted = Color(0xFFB9AECB);
const Color kAccent = Color(0xFFFFC96B);
const Color kPaper = Color(0xFFFFF8EC);

class Mood {
  final String name;
  final Color light;
  final Color dark;
  const Mood(this.name, this.light, this.dark);
}

const List<Mood> kMoods = [
  Mood('Happy', Color(0xFFFFD45C), Color(0xFFD48A10)),
  Mood('Calm', Color(0xFF6CC7FF), Color(0xFF1F6FB0)),
  Mood('Loved', Color(0xFFFF8FB8), Color(0xFFC23A6E)),
  Mood('Proud', Color(0xFF7EE39A), Color(0xFF23864A)),
  Mood('Thankful', Color(0xFFC5A0FF), Color(0xFF6A3FC0)),
];

// ---------------------------------------------------------------------------
// A single memory in the jar
// ---------------------------------------------------------------------------

class Note {
  final int id;
  final String text;
  final int mood;
  final DateTime date;

  Note({required this.id, required this.text, required this.mood, required this.date});

  Map<String, dynamic> toJson() =>
      {'id': id, 'text': text, 'mood': mood, 'date': date.toIso8601String()};

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        id: j['id'] as int,
        text: j['text'] as String,
        mood: j['mood'] as int,
        date: DateTime.parse(j['date'] as String),
      );
}

// ---------------------------------------------------------------------------
// App
// ---------------------------------------------------------------------------

class GratitudeApp extends StatelessWidget {
  const GratitudeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Gratitude Jar',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: Brightness.dark,
        ),
      ),
      home: const JarScreen(),
    );
  }
}

class JarScreen extends StatefulWidget {
  const JarScreen({super.key});

  @override
  State<JarScreen> createState() => _JarScreenState();
}

class _JarScreenState extends State<JarScreen> with SingleTickerProviderStateMixin {
  static const String _saveKey = 'gratitude-jar-v1';
  static const int _maxVisible = 63;

  final TextEditingController _text = TextEditingController();
  final Random _random = Random();
  late final AnimationController _shake;

  List<Note> _notes = [];
  int _mood = 0;
  int? _justAddedId;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _text.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _shake.dispose();
    _text.dispose();
    super.dispose();
  }

  // ---------- saving ----------

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_saveKey);
    if (raw == null) return;
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    setState(() => _notes = list.map(Note.fromJson).toList());
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_saveKey, jsonEncode(_notes.map((n) => n.toJson()).toList()));
  }

  // ---------- actions ----------

  void _addNote() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final note = Note(
      id: DateTime.now().millisecondsSinceEpoch,
      text: text,
      mood: _mood,
      date: DateTime.now(),
    );
    setState(() {
      _notes.add(note);
      _justAddedId = note.id;
      _text.clear();
    });
    _save();
    const messages = ['Saved! 🌟', 'Into the jar it goes ✨', 'Lovely moment 💛', 'One more reason to smile 😊'];
    _toast(messages[_random.nextInt(messages.length)]);
  }

  Future<void> _shakeForMemory() async {
    if (_notes.isEmpty) {
      _toast('Add a memory first 🙂');
      return;
    }
    await _shake.forward(from: 0);
    if (!mounted) return;
    _openNote(_notes[_random.nextInt(_notes.length)]);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: const TextStyle(color: Color(0xFF2B2233))),
        backgroundColor: kPaper,
        behavior: SnackBarBehavior.floating,
        width: 260,
        duration: const Duration(milliseconds: 1600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ));
  }

  int get _streak {
    final days = _notes.map((n) => DateUtils.dateOnly(n.date)).toSet();
    var day = DateUtils.dateOnly(DateTime.now());
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  void _openNote(Note note) {
    final mood = kMoods[note.mood % kMoods.length];
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: kPaper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Marble(mood: mood, size: 22),
                const SizedBox(height: 12),
                Text(
                  '“${note.text}”',
                  style: const TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 21,
                    height: 1.4,
                    color: Color(0xFF2B2233),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${mood.name} · ${MaterialLocalizations.of(ctx).formatFullDate(note.date)}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF8A7D93)),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () async {
                        final sure = await _confirmRemove(ctx);
                        if (!sure || !ctx.mounted) return;
                        Navigator.pop(ctx);
                        setState(() => _notes.removeWhere((n) => n.id == note.id));
                        _save();
                        _toast('Removed');
                      },
                      child: const Text('Remove', style: TextStyle(color: Color(0xFFC0504D))),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close ✕', style: TextStyle(color: Color(0xFF6B5A7A))),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmRemove(BuildContext ctx) async {
    final answer = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Remove this memory?'),
        content: const Text('It will be taken out of the jar for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    return answer ?? false;
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [kBgTop, Color(0xFF2B1F45), kBgBottom],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth > 700;
                    final writer = _writingCard();
                    final jar = _jarSection();
                    return Column(
                      children: [
                        _header(),
                        const SizedBox(height: 28),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: writer),
                              const SizedBox(width: 34),
                              Expanded(child: jar),
                            ],
                          )
                        else ...[
                          writer,
                          const SizedBox(height: 30),
                          jar,
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      children: [
        RichText(
          text: const TextSpan(
            style: TextStyle(fontFamily: 'Georgia', fontSize: 40, color: kInk),
            children: [
              TextSpan(text: 'Gratitude '),
              TextSpan(text: 'Jar', style: TextStyle(color: kAccent)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Drop one good thing into the jar each day. Shake it when you need a smile.',
          textAlign: TextAlign.center,
          style: TextStyle(color: kMuted, fontSize: 15),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _stat('${_notes.length}', 'MEMORIES'),
            const SizedBox(width: 12),
            _stat('$_streak', 'DAY STREAK 🔥'),
          ],
        ),
      ],
    );
  }

  Widget _stat(String value, String label) {
    return Container(
      constraints: const BoxConstraints(minWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: _glassBox(14),
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: kAccent)),
          Text(label, style: const TextStyle(fontSize: 11, color: kMuted, letterSpacing: 1)),
        ],
      ),
    );
  }

  BoxDecoration _glassBox(double radius) => BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      );

  Widget _writingCard() {
    final canAdd = _text.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _glassBox(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('What made you smile today?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: kInk)),
          const SizedBox(height: 4),
          const Text('Big or tiny: a good cup of tea counts.',
              style: TextStyle(fontSize: 13, color: kMuted)),
          const SizedBox(height: 14),
          TextField(
            controller: _text,
            maxLines: 4,
            maxLength: 140,
            style: const TextStyle(color: kInk, fontSize: 15),
            decoration: InputDecoration(
              hintText: 'e.g. My friend helped me fix my code 😊',
              hintStyle: TextStyle(color: kMuted.withValues(alpha: 0.6)),
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.25),
              counterStyle: const TextStyle(color: kMuted),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: kAccent),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text('How did it feel?', style: TextStyle(fontSize: 13, color: kMuted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < kMoods.length; i++)
                _moodChip(i),
            ],
          ),
          const SizedBox(height: 18),
          _bigButton(
            label: 'Drop it in the jar ✨',
            onTap: canAdd ? _addNote : null,
          ),
        ],
      ),
    );
  }

  Widget _moodChip(int i) {
    final selected = _mood == i;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _mood = i),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: selected ? 0.14 : 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? kInk : Colors.transparent, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 8, backgroundColor: kMoods[i].light),
            const SizedBox(width: 7),
            Text(kMoods[i].name, style: const TextStyle(fontSize: 13, color: kInk)),
          ],
        ),
      ),
    );
  }

  Widget _bigButton({required String label, required VoidCallback? onTap}) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFFFFD88A), Color(0xFFFF9E6B)]),
          ),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: Center(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF2A1B10))),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _jarSection() {
    return Column(
      children: [
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) {
            // a wobble that gets smaller as it settles
            final t = _shake.value;
            final angle = sin(t * pi * 6) * 0.14 * (1 - t);
            return Transform.rotate(angle: angle, child: child);
          },
          child: _jar(),
        ),
        const SizedBox(height: 18),
        SizedBox(width: 260, child: _bigButton(label: 'Shake for a memory 🎲', onTap: _shakeForMemory)),
        const SizedBox(height: 10),
        const Text('Tap any marble to read it', style: TextStyle(fontSize: 13, color: kMuted)),
      ],
    );
  }

  // Where marble number i sits inside the jar (bottom-up, honeycomb rows).
  Offset _spot(int i, int id) {
    const int perRow = 7;
    const double gap = 30.0;
    const double size = 30.0;
    const double bodyHeight = 294.0;
    final row = i ~/ perRow, col = i % perRow;
    final offset = row.isOdd ? gap / 2 : 0.0;
    final jitter = ((id * 9301 + 49297) % 233280) / 233280 * 6 - 3;
    final x = 12 + offset + col * gap + jitter;
    final y = bodyHeight - 14 - size - row * (gap - 4);
    return Offset(x, y);
  }

  Widget _jar() {
    final visible = _notes.length > _maxVisible
        ? _notes.sublist(_notes.length - _maxVisible)
        : _notes;
    final rim = Colors.white.withValues(alpha: 0.35);

    return SizedBox(
      width: 260,
      height: 340,
      child: Stack(
        children: [
          // neck
          Positioned(
            left: 55,
            top: 28,
            width: 150,
            height: 20,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                border: Border(left: BorderSide(color: rim, width: 3), right: BorderSide(color: rim, width: 3)),
              ),
            ),
          ),
          // glass body
          Positioned(
            left: 0,
            right: 0,
            top: 46,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(34), bottom: Radius.circular(46)),
                border: Border.all(color: rim, width: 3),
                gradient: LinearGradient(colors: [
                  Colors.white.withValues(alpha: 0.12),
                  Colors.white.withValues(alpha: 0.03),
                  Colors.white.withValues(alpha: 0.02),
                  Colors.white.withValues(alpha: 0.10),
                ], stops: const [0, 0.3, 0.7, 1]),
                boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 60, offset: Offset(0, 30))],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(31), bottom: Radius.circular(43)),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (_notes.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(30),
                          child: Text(
                            'Your jar is empty.\nWrite your first happy moment ✍️',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: kMuted, fontSize: 14, height: 1.5),
                          ),
                        ),
                      ),
                    for (var i = 0; i < visible.length; i++) _placedMarble(i, visible[i]),
                    // shine on the glass
                    Positioned(
                      left: 15,
                      top: 20,
                      width: 14,
                      height: 200,
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // wooden lid
          Positioned(
            left: 45,
            top: 0,
            width: 170,
            height: 30,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFC98A4B), Color(0xFF8A5A2C)],
                ),
              ),
              alignment: const Alignment(0, -0.55),
              child: Container(
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placedMarble(int i, Note note) {
    final p = _spot(i, note.id);
    final mood = kMoods[note.mood % kMoods.length];
    Widget marble = GestureDetector(
      onTap: () => _openNote(note),
      child: MouseRegion(cursor: SystemMouseCursors.click, child: Marble(mood: mood, size: 30)),
    );

    // The newest marble falls in from the top with a little bounce.
    if (note.id == _justAddedId) {
      marble = TweenAnimationBuilder<double>(
        key: ValueKey(note.id),
        tween: Tween(begin: -(p.dy + 60), end: 0),
        duration: const Duration(milliseconds: 900),
        curve: Curves.bounceOut,
        builder: (context, dy, child) => Transform.translate(offset: Offset(0, dy), child: child),
        child: marble,
      );
    }

    return Positioned(left: p.dx, top: p.dy, child: marble);
  }
}

// ---------------------------------------------------------------------------
// A glowing glass marble
// ---------------------------------------------------------------------------

class Marble extends StatelessWidget {
  final Mood mood;
  final double size;
  const Marble({super.key, required this.mood, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.36, -0.4),
          radius: 0.85,
          colors: [Colors.white, mood.light, mood.dark],
          stops: const [0.08, 0.38, 1],
        ),
        boxShadow: [BoxShadow(color: mood.light.withValues(alpha: 0.7), blurRadius: 14)],
      ),
    );
  }
}
