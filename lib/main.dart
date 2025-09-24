import 'dart:convert';
import 'dart:math';
import 'package:daliy_routine/streak_page.dart'; // Assuming streak_page.dart is in the same directory
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:confetti/confetti.dart';

void main() => runApp(const DailyRoutineApp());

class DailyRoutineApp extends StatelessWidget {
  const DailyRoutineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daily Routine',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.indigo,
        scaffoldBackgroundColor: Colors.grey[50],
        cardTheme: CardThemeData(
          elevation: 6,
          shadowColor: Colors.indigo.withOpacity(0.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            elevation: 4,
          ),
        ),
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme).apply(
          bodyColor: Colors.grey[800],
          displayColor: Colors.indigo[900],
        ),
        colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.indigo).copyWith(secondary: Colors.amber),
      ),
      home: const HomeScreen(),
    );
  }
}

/// Model for a task
class Task {
  String id;
  String title;
  String description;
  TaskType type; // toggle or counter
  int target; // for counter tasks (e.g., 4000 ml -> 4000)
  int progress; // current progress for counter
  bool done; // for binary tasks

  Task({
    required this.id,
    required this.title,
    this.description = '',
    required this.type,
    this.target = 1,
    this.progress = 0,
    this.done = false,
  });

  double percent() {
    if (type == TaskType.toggle) return done ? 1.0 : 0.0;
    if (target == 0) return 0.0;
    return (progress / target).clamp(0.0, 1.0);
  }

  bool completedToday() {
    if (type == TaskType.toggle) return done;
    return progress >= target;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'type': type.index,
        'target': target,
        'progress': progress,
        'done': done,
      };

  factory Task.fromMap(Map<String, dynamic> m) => Task(
        id: m['id'],
        title: m['title'],
        description: m['description'] ?? '',
        type: TaskType.values[m['type'] ?? 0],
        target: (m['target'] ?? 1) as int,
        progress: (m['progress'] ?? 0) as int,
        done: (m['done'] ?? false) as bool,
      );
}

enum TaskType { toggle, counter }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  static const String _kTasksKey = 'daily_tasks_v1';
  static const String _kLastResetKey = 'last_reset_date_v1';
  static const String _kStreakKey = 'streak_v1';
  static const String _kLastCompletedKey = 'last_completed_date_v1';
  List<Task> tasks = [];
  bool loaded = false;
  late ConfettiController _confettiController;
  int streak = 0;
  bool _celebratedToday = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    _loadTasks();
    _loadStreak();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _loadStreak() async {
    final prefs = await SharedPreferences.getInstance();
    streak = prefs.getInt(_kStreakKey) ?? 0;
    final String? lastCompleted = prefs.getString(_kLastCompletedKey);
    final today = DateTime.now();
    final todayStr = today.toIso8601String().split('T')[0];

    if (lastCompleted != null) {
      final lastDate = DateTime.parse(lastCompleted);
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

    _celebratedToday = (lastCompleted == todayStr);
    setState(() {});
  }

  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = DateTime.now().toIso8601String().split('T')[0];
    final lastReset = prefs.getString(_kLastResetKey);

    // default starter tasks
    final defaultTasks = [
      Task(
        id: 'water',
        title: 'Drink Water',
        description: 'Goal: 4 liters',
        type: TaskType.counter,
        target: 4000, // ml
        progress: 0,
      ),
      Task(
        id: 'meditation',
        title: 'Meditation',
        description: 'Morning meditation (10-20 min)',
        type: TaskType.toggle,
      ),
      Task(
        id: 'communication',
        title: 'Improve Communication',
        description: 'Practice speaking or reading aloud for 20 mins',
        type: TaskType.toggle,
      ),
      Task(
        id: 'exercise',
        title: 'Exercise',
        description: 'Short workout / walk 30 mins',
        type: TaskType.toggle,
      ),
    ];

    if (lastReset == null || lastReset != todayStr) {
      // It's a new day: reset progress
      tasks = defaultTasks;
      await prefs.setString(_kLastResetKey, todayStr);
      await prefs.setString(
        _kTasksKey,
        jsonEncode(tasks.map((t) => t.toMap()).toList()),
      );
    } else {
      final saved = prefs.getString(_kTasksKey);
      if (saved == null) {
        tasks = defaultTasks;
        await prefs.setString(
          _kTasksKey,
          jsonEncode(tasks.map((t) => t.toMap()).toList()),
        );
      } else {
        try {
          final decoded = jsonDecode(saved) as List<dynamic>;
          tasks = decoded.map((e) => Task.fromMap(Map<String, dynamic>.from(e))).toList();
        } catch (e) {
          tasks = defaultTasks;
        }
      }
    }

    setState(() => loaded = true);
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kTasksKey,
      jsonEncode(tasks.map((t) => t.toMap()).toList()),
    );
  }

  void _toggleTask(Task task) {
    setState(() {
      if (task.type == TaskType.toggle) {
        task.done = !task.done;
        if (task.done) _maybeCelebrate();
      }
    });
    _saveTasks();
  }

  void _addProgress(Task task, int amount) {
    if (task.type != TaskType.counter) return;
    setState(() {
      int newVal = task.progress + amount;
      if (newVal < 0) newVal = 0;
      if (newVal > task.target) newVal = task.target;
      task.progress = newVal;
      if (task.progress >= task.target) _maybeCelebrate();
    });
    _saveTasks();
  }

  void _setProgress(Task task, int value) {
    if (task.type != TaskType.counter) return;
    setState(() {
      int newVal = value;
      if (newVal < 0) newVal = 0;
      if (newVal > task.target) newVal = task.target;
      task.progress = newVal;
      if (task.progress >= task.target) _maybeCelebrate();
    });
    _saveTasks();
  }

  Future<void> _maybeCelebrate() async {
    final allDone = tasks.every((t) => t.completedToday());
    if (allDone && !_celebratedToday) {
      _confettiController.play();

      final prefs = await SharedPreferences.getInstance();
      final today = DateTime.now();
      final todayStr = today.toIso8601String().split('T')[0];
      String? lastCompleted = prefs.getString(_kLastCompletedKey);

      if (lastCompleted != null) {
        final lastDate = DateTime.parse(lastCompleted);
        final yesterday = today.subtract(const Duration(days: 1));
        if (lastDate.year == yesterday.year &&
            lastDate.month == yesterday.month &&
            lastDate.day == yesterday.day) {
          streak += 1;
        } else {
          streak = 1;
        }
      } else {
        streak = 1;
      }

      await prefs.setInt(_kStreakKey, streak);
      await prefs.setString(_kLastCompletedKey, todayStr);
      _celebratedToday = true;
      setState(() {});

      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) {
          showDialog(context: context, builder: (_) => const CongratsDialog());
        }
      });
    }
  }

  void _resetToday() async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = DateTime.now().toIso8601String().split('T')[0];
    await prefs.setString(_kLastResetKey, todayStr);
    setState(() {
      for (var t in tasks) {
        t.done = false;
        t.progress = 0;
      }
    });
    await _saveTasks();
  }

  void _editTaskDialog({Task? taskToEdit}) {
    final titleController = TextEditingController(text: taskToEdit?.title ?? '');
    final descController = TextEditingController(text: taskToEdit?.description ?? '');
    bool isCounter = (taskToEdit?.type == TaskType.counter);
    final targetController = TextEditingController(text: (taskToEdit?.target ?? 1).toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, modalSetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      taskToEdit == null ? 'Add Task' : 'Edit Task',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Type:'),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: const Text('Toggle'),
                      selected: !isCounter,
                      onSelected: (v) {
                        modalSetState(() => isCounter = false);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Counter'),
                      selected: isCounter,
                      onSelected: (v) {
                        modalSetState(() => isCounter = true);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (isCounter)
                  TextField(
                    controller: targetController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Target (e.g., 4000)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                  ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    final t = titleController.text.trim();
                    if (t.isEmpty) return;
                    final desc = descController.text.trim();
                    final target = int.tryParse(targetController.text.trim()) ?? 1;

                    if (taskToEdit == null) {
                      final newTask = Task(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        title: t,
                        description: desc,
                        type: isCounter ? TaskType.counter : TaskType.toggle,
                        target: isCounter ? max(1, target) : 1,
                      );
                      setState(() => tasks.add(newTask));
                    } else {
                      setState(() {
                        taskToEdit.title = t;
                        taskToEdit.description = desc;
                        taskToEdit.type = isCounter ? TaskType.counter : TaskType.toggle;
                        taskToEdit.target = isCounter ? max(1, target) : 1;
                        // ensure progress/done remain valid after change
                        if (taskToEdit.type == TaskType.toggle) {
                          taskToEdit.done = (taskToEdit.progress >= taskToEdit.target);
                          taskToEdit.progress = 0;
                        } else {
                          taskToEdit.done = false;
                          if (taskToEdit.progress > taskToEdit.target) taskToEdit.progress = taskToEdit.target;
                        }
                      });
                    }

                    _saveTasks();
                    Navigator.pop(context);
                  },
                  child: Text(taskToEdit == null ? 'Add' : 'Save'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Routine'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'View Streaks',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const StreakPage()),
              );
            },
            icon: const Icon(Icons.local_fire_department),
          ),
          IconButton(
            tooltip: 'Reset today',
            onPressed: () {
              _resetToday();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Today has been reset')),
              );
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editTaskDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Task'),
      ),
      body: Stack(
        children: [
          if (!loaded)
            const Center(child: CircularProgressIndicator())
          else
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildTodaySummary(),
                  const SizedBox(height: 16),
                  Expanded(child: _buildTaskList()),
                ],
              ),
            ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              emissionFrequency: 0.02,
              numberOfParticles: 50,
              maxBlastForce: 30,
              minBlastForce: 10,
              gravity: 0.3,
              colors: const [Colors.indigo, Colors.amber, Colors.green, Colors.pink, Colors.blue],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodaySummary() {
    final completedCount = tasks.where((t) => t.completedToday()).length;
    final total = tasks.length;
    final percent = total == 0 ? 0.0 : completedCount / total;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: percent),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => SizedBox(
                width: 80,
                height: 80,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: value,
                      strokeWidth: 8,
                      backgroundColor: Colors.grey[200],
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
                    ),
                    Text(
                      '${(value * 100).round()}%',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Today', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
                  const SizedBox(height: 8),
                  Text(
                    '$completedCount of $total tasks completed',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 12),
                  _buildMotivationBar(percent),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMotivationBar(double percent) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          height: 12,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(20),
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOut,
            width: constraints.maxWidth * percent,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Colors.indigo, Colors.indigo.shade300]),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTaskList() {
    return ListView.separated(
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final t = tasks[index];
        return _buildTaskCard(t);
      },
    );
  }

  Widget _buildTaskCard(Task t) {
    return GestureDetector(
      onTap: () {
        if (t.type == TaskType.toggle) {
          _toggleTask(t);
        } else {
          _showCounterControls(t);
        }
      },
      onLongPress: () => _editTaskDialog(taskToEdit: t),
      child: Hero(
        tag: t.id,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildLeading(t),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (t.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          t.description,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      _buildProgressBar(t),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                _buildTrailing(t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeading(Task t) {
    if (t.type == TaskType.toggle) {
      return GestureDetector(
        onTap: () => _toggleTask(t),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            gradient: t.done
                ? LinearGradient(colors: [Colors.indigo, Colors.indigo.shade400])
                : LinearGradient(colors: [Colors.white, Colors.grey.shade100]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: t.done ? Colors.indigo : Colors.grey.shade300,
              width: 2,
            ),
            boxShadow: t.done
                ? [
                    BoxShadow(
                      color: Colors.indigo.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Icon(
            t.done ? Icons.check_circle : Icons.circle_outlined,
            color: t.done ? Colors.white : Colors.grey.shade500,
            size: 32,
          ),
        ),
      );
    } else {
      return SizedBox(
        width: 60,
        height: 60,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: t.percent()),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOut,
              builder: (context, value, child) => CircularProgressIndicator(
                value: value,
                strokeWidth: 6,
                backgroundColor: Colors.grey[200],
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
              ),
            ),
            Text(
              '${(t.percent() * 100).round()}%',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildProgressBar(Task t) {
    if (t.type == TaskType.toggle) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        height: 8,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(8),
        ),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: t.done ? 1.0 : 0.0,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Colors.indigo, Colors.indigo.shade300]),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      );
    } else {
      final displayText = '${t.progress} / ${t.target}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            height: 8,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: t.percent(),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.indigo, Colors.indigo.shade300]),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            displayText,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
        ],
      );
    }
  }

  Widget _buildTrailing(Task t) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: () => _editTaskDialog(taskToEdit: t),
          icon: const Icon(Icons.edit, size: 22, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        IconButton(
          onPressed: () {
            setState(() => tasks.removeWhere((x) => x.id == t.id));
            _saveTasks();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Task removed')));
          },
          icon: const Icon(Icons.delete_outline, size: 22, color: Colors.grey),
        ),
      ],
    );
  }

  void _showCounterControls(Task t) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, modalSetState) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${t.progress} / ${t.target}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.indigo),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      _addProgress(t, -100);
                      modalSetState(() {});
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                    child: const Text('-100'),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () {
                      _addProgress(t, 100);
                      modalSetState(() {});
                    },
                    child: const Text('+100'),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () {
                      _setProgress(t, t.target);
                      modalSetState(() {});
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    child: const Text('Mark Done'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Slider(
                value: t.progress.toDouble(),
                min: 0,
                max: t.target.toDouble(),
                activeColor: Colors.indigo,
                onChanged: (v) {
                  modalSetState(() => t.progress = v.round());
                },
                onChangeEnd: (v) => _setProgress(t, v.round()),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class CongratsDialog extends StatelessWidget {
  const CongratsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 8,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.indigo.shade50, Colors.white],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, size: 72, color: Colors.amber),
            const SizedBox(height: 16),
            Text(
              'Well Done!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              'You have completed all your tasks for today. Keep the momentum going!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[700]),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Awesome!'),
            ),
          ],
        ),
      ),
    );
  }
}