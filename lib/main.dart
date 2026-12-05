import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const StudyFlowApp());

const kDevName = 'احمد عصام محمد توفيق حسن';

class StudyFlowApp extends StatefulWidget {
  const StudyFlowApp({super.key});
  @override
  State<StudyFlowApp> createState() => _StudyFlowAppState();
}

class _StudyFlowAppState extends State<StudyFlowApp> {
  bool ar = false;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => setState(() => ar = p.getBool('ar') ?? false));
  }

  void setLang(bool v) async {
    setState(() => ar = v);
    final p = await SharedPreferences.getInstance();
    await p.setBool('ar', v);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StudyFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF35E0B8), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0B0D15),
        fontFamily: ar ? 'Roboto' : null,
      ),
      home: HomePage(ar: ar, onLang: setLang),
    );
  }
}

class HomePage extends StatefulWidget {
  final bool ar;
  final ValueChanged<bool> onLang;
  const HomePage({super.key, required this.ar, required this.onLang});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  static const focusMinutes = 25;
  static const breakMinutes = 5;

  int secondsLeft = focusMinutes * 60;
  bool running = false;
  bool onBreak = false;
  Timer? timer;
  int sessionsToday = 0;
  int streak = 0;
  int totalMinutes = 0;
  String examName = '';
  DateTime? examDate;

  String t(String en, String ar) => widget.ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      sessionsToday = p.getInt('sessions') ?? 0;
      streak = p.getInt('streak') ?? 0;
      totalMinutes = p.getInt('minutes') ?? 0;
      examName = p.getString('examName') ?? '';
      final d = p.getString('examDate');
      examDate = d == null ? null : DateTime.tryParse(d);
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('sessions', sessionsToday);
    await p.setInt('streak', streak);
    await p.setInt('minutes', totalMinutes);
    if (examName.isNotEmpty) await p.setString('examName', examName);
    if (examDate != null) await p.setString('examDate', examDate!.toIso8601String());
  }

  void toggle() {
    if (running) {
      timer?.cancel();
      setState(() => running = false);
      return;
    }
    setState(() => running = true);
    timer = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (secondsLeft <= 1) {
        tm.cancel();
        HapticFeedback.mediumImpact();
        setState(() {
          running = false;
          if (onBreak) {
            onBreak = false;
            secondsLeft = focusMinutes * 60;
          } else {
            onBreak = true;
            secondsLeft = breakMinutes * 60;
            sessionsToday += 1;
            totalMinutes += focusMinutes;
            if (sessionsToday == 1) streak += 1;
          }
        });
        _save();
        _showDone();
        return;
      }
      setState(() => secondsLeft -= 1);
    });
  }

  void reset() {
    timer?.cancel();
    setState(() {
      running = false;
      onBreak = false;
      secondsLeft = focusMinutes * 60;
    });
  }

  void _showDone() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF141826),
        title: Text(t('Session finished', 'خلصت الجلسة')),
        content: Text(onBreak
            ? t('Take 5 minutes. Stand up, drink water.', 'خد ٥ دقايق. قوم واشرب مية.')
            : t('25 focused minutes logged.', '٢٥ دقيقة تركيز اتسجلت.')),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('OK', 'تمام')))],
      ),
    );
  }

  Future<void> pickExam() async {
    final nameCtrl = TextEditingController(text: examName);
    final picked = await showDatePicker(
      context: context,
      initialDate: examDate ?? DateTime.now().add(const Duration(days: 14)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (c, child) => Theme(
        data: Theme.of(c).copyWith(colorScheme: const ColorScheme.dark(primary: Color(0xFF35E0B8))),
        child: child!,
      ),
    );
    if (picked == null) return;
    if (!mounted) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF141826),
        title: Text(t('What is the exam?', 'الامتحان إيه؟')),
        content: TextField(controller: nameCtrl, decoration: InputDecoration(hintText: t('maths, physics...', 'رياضة، فيزياء...'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Cancel', 'إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(context, nameCtrl.text.trim()), child: Text(t('Save', 'حفظ'))),
        ],
      ),
    );
    setState(() {
      examDate = picked;
      examName = (name == null || name.isEmpty) ? t('Exam', 'امتحان') : name;
    });
    _save();
  }

  int? get daysLeft => examDate == null ? null : DateTime(examDate!.year, examDate!.month, examDate!.day).difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).inDays;

  @override
  Widget build(BuildContext context) {
    final total = (onBreak ? breakMinutes : focusMinutes) * 60;
    final progress = 1 - (secondsLeft / total);
    final mm = (secondsLeft ~/ 60).toString().padLeft(2, '0');
    final ss = (secondsLeft % 60).toString().padLeft(2, '0');
    final cs = Theme.of(context).colorScheme;

    return Directionality(
      textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text('StudyFlow', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -.5, color: cs.onSurface)),
          actions: [
            TextButton(onPressed: () => widget.onLang(!widget.ar), child: Text(widget.ar ? 'English' : 'العربية')),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(t('Focus now, thank yourself later.', 'ركّز دلوقتي، واشكر نفسك بعدين.'),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: cs.onSurface)),
              const SizedBox(height: 6),
              Text(t('25 minutes of work, 5 minutes of rest. No account, nothing leaves your phone.',
                      '٢٥ دقيقة شغل و٥ دقايق راحة. بدون حساب، ومفيش حاجة بتطلع من تليفونك.'),
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.5)),
              const SizedBox(height: 22),
              Center(
                child: SizedBox(
                  width: 250,
                  height: 250,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 250,
                        height: 250,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 12,
                          backgroundColor: Colors.white10,
                          valueColor: AlwaysStoppedAnimation(onBreak ? const Color(0xFFFFB020) : const Color(0xFF35E0B8)),
                        ),
                      ),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('$mm:$ss', style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                        Text(onBreak ? t('break', 'راحة') : t('focus', 'تركيز'), style: TextStyle(color: cs.onSurfaceVariant)),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: toggle,
                    icon: Icon(running ? Icons.pause : Icons.play_arrow),
                    label: Text(running ? t('Pause', 'إيقاف') : t('Start', 'ابدأ')),
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(onPressed: reset, style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20)), child: Text(t('Reset', 'إعادة'))),
              ]),
              const SizedBox(height: 24),
              Card(
                color: const Color(0xFF141826),
                child: ListTile(
                  leading: const Icon(Icons.event_available),
                  title: Text(examDate == null ? t('Add your exam date', 'ضيف تاريخ امتحانك') : examName),
                  subtitle: Text(examDate == null
                      ? t('StudyFlow counts the days for you', 'StudyFlow بيعد الأيام لك')
                      : '${examDate!.year}-${examDate!.month.toString().padLeft(2, '0')}-${examDate!.day.toString().padLeft(2, '0')} · ${daysLeft} ${t('days left', 'يوم باقي')}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: pickExam,
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                _stat(t('Sessions today', 'جلسات النهارده'), '$sessionsToday'),
                const SizedBox(width: 10),
                _stat(t('Day streak', 'أيام متتابعة'), '$streak'),
                const SizedBox(width: 10),
                _stat(t('Minutes total', 'دقايق إجمالي'), '$totalMinutes'),
              ]),
              const SizedBox(height: 26),
              const Divider(),
              const SizedBox(height: 10),
              Text(t('Made by', 'من تطوير'), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
              const SizedBox(height: 4),
              const Text(kDevName, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('Ahmed Essam · Egypt', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: const Color(0xFF141826), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          ]),
        ),
      );
}
