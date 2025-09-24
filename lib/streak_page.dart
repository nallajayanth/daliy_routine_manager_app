import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

class StreakPage extends StatefulWidget {
  const StreakPage({super.key});

  @override
  State<StreakPage> createState() => _StreakPageState();
}

class _StreakPageState extends State<StreakPage> {
  static const String _kStreakKey = 'streak_v1';
  static const String _kLastCompletedKey = 'last_completed_date_v1';
  int streak = 0;

  @override
  void initState() {
    super.initState();
    _loadStreak();
  }

  Future<void> _loadStreak() async {
    final prefs = await SharedPreferences.getInstance();
    streak = prefs.getInt(_kStreakKey) ?? 0;
    final String? lastCompleted = prefs.getString(_kLastCompletedKey);

    if (lastCompleted != null) {
      final lastDate = DateTime.parse(lastCompleted);
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      final normalizedYesterday = DateTime(yesterday.year, yesterday.month, yesterday.day);
      if (lastDate.isBefore(normalizedYesterday)) {
        streak = 0;
        await prefs.setInt(_kStreakKey, streak);
      }
    } else if (streak > 0) {
      streak = 0;
      await prefs.setInt(_kStreakKey, streak);
    }

    setState(() {});
  }

  void _shareStreak() {
    final message = "🔥 I’ve maintained my daily routine streak for $streak days! 💪\nLet’s stay consistent together!";
    Share.share(message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Streak"),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              "🔥 Current Streak",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.indigo),
            ),
            const SizedBox(height: 24),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: streak),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOut,
              builder: (context, value, child) => Text(
                "$value Days",
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.deepOrange,
                ),
              ),
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              onPressed: _shareStreak,
              icon: const Icon(Icons.share),
              label: const Text("Share My Streak"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}