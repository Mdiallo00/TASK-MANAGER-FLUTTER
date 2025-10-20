// Flutter Task Manager (SQLite Version)
// Save this file as lib/main.dart
// Add to pubspec.yaml dependencies:
//   sqflite: ^2.3.0
//   path: ^1.8.3
// Then run: flutter pub get

import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await DatabaseHelper.instance.database;
  runApp(MyApp());
}

class MyApp extends StatefulWidget {
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool isDark = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager',
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      home: TaskListScreen(
        onToggleTheme: (value) => setState(() => isDark = value),
        isDark: isDark,
      ),
    );
  }
}

enum Priority { Low, Medium, High }

extension PriorityExtension on Priority {
  String get name {
    switch (this) {
      case Priority.High:
        return 'High';
      case Priority.Medium:
        return 'Medium';
      case Priority.Low:
        return 'Low';
    }
  }

  int get sortValue {
    switch (this) {
      case Priority.High:
        return 3;
      case Priority.Medium:
        return 2;
      case Priority.Low:
        return 1;
    }
  }
}

class Task {
  int? id;
  String name;
  bool completed;
  Priority priority;

  Task({this.id, required this.name, this.completed = false, this.priority = Priority.Medium});

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'completed': completed ? 1 : 0,
      'priority': priority.index,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id'],
      name: map['name'],
      completed: map['completed'] == 1,
      priority: Priority.values[map['priority']],
    );
  }
}

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final path = join(await getDatabasesPath(), 'tasks.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
        CREATE TABLE tasks (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT,
          completed INTEGER,
          priority INTEGER
        )
        ''');
      },
    );
  }

  Future<List<Task>> getTasks() async {
    final db = await database;
    final maps = await db.query('tasks');
    return maps.map((e) => Task.fromMap(e)).toList();
  }

  Future<void> insertTask(Task task) async {
    final db = await database;
    await db.insert('tasks', task.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateTask(Task task) async {
    final db = await database;
    await db.update('tasks', task.toMap(), where: 'id = ?', whereArgs: [task.id]);
  }

  Future<void> deleteTask(int id) async {
    final db = await database;
    await db.delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAllTasks() async {
    final db = await database;
    await db.delete('tasks');
  }
}

class TaskListScreen extends StatefulWidget {
  final Function(bool) onToggleTheme;
  final bool isDark;

  TaskListScreen({required this.onToggleTheme, required this.isDark});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final TextEditingController _controller = TextEditingController();
  Priority _selectedPriority = Priority.Medium;
  List<Task> tasks = [];

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final db = DatabaseHelper.instance;
    final data = await db.getTasks();
    setState(() {
      tasks = data;
      _sortTasks();
    });
  }

  Future<void> _addTask() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final newTask = Task(name: text, priority: _selectedPriority);
    await DatabaseHelper.instance.insertTask(newTask);
    _controller.clear();
    _selectedPriority = Priority.Medium;
    await _loadTasks();
  }

  Future<void> _toggleCompleted(Task task, bool? value) async {
    task.completed = value ?? false;
    await DatabaseHelper.instance.updateTask(task);
    await _loadTasks();
  }

  Future<void> _deleteTask(Task task) async {
    await DatabaseHelper.instance.deleteTask(task.id!);
    await _loadTasks();
  }

  Future<void> _changePriority(Task task, Priority newPriority) async {
    task.priority = newPriority;
    await DatabaseHelper.instance.updateTask(task);
    await _loadTasks();
  }

  Future<void> _deleteAll() async {
    await DatabaseHelper.instance.deleteAllTasks();
    await _loadTasks();
  }

  void _sortTasks() {
    tasks.sort((a, b) => b.priority.sortValue.compareTo(a.priority.sortValue));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Task Manager (SQLite)'),
        actions: [
          Row(
            children: [
              Icon(widget.isDark ? Icons.dark_mode : Icons.light_mode),
              Switch(value: widget.isDark, onChanged: widget.onToggleTheme),
            ],
          ),
          IconButton(
            icon: Icon(Icons.delete_forever),
            tooltip: 'Delete all tasks',
            onPressed: _deleteAll,
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(labelText: 'Enter task name', border: OutlineInputBorder()),
                    onSubmitted: (_) => _addTask(),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<Priority>(
                    value: _selectedPriority,
                    decoration: InputDecoration(border: OutlineInputBorder(), labelText: 'Priority'),
                    items: Priority.values.map((p) => DropdownMenuItem(value: p, child: Text(p.name))).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedPriority = v);
                    },
                  ),
                ),
                SizedBox(width: 8),
                ElevatedButton(onPressed: _addTask, child: Text('Add'))
              ],
            ),
            SizedBox(height: 12),
            Expanded(
              child: tasks.isEmpty
                  ? Center(child: Text('No tasks yet'))
                  : ListView.builder(
                      itemCount: tasks.length,
                      itemBuilder: (context, idx) {
                        final task = tasks[idx];
                        return Card(
                          child: ListTile(
                            leading: Checkbox(value: task.completed, onChanged: (v) => _toggleCompleted(task, v)),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    task.name,
                                    style: TextStyle(
                                      decoration: task.completed ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Theme.of(context).dividerColor),
                                  ),
                                  child: Text(task.priority.name),
                                ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DropdownButton<Priority>(
                                  value: task.priority,
                                  underline: SizedBox.shrink(),
                                  items: Priority.values.map((p) => DropdownMenuItem(value: p, child: Text(p.name))).toList(),
                                  onChanged: (v) {
                                    if (v != null) _changePriority(task, v);
                                  },
                                ),
                                IconButton(icon: Icon(Icons.delete), onPressed: () => _deleteTask(task))
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
