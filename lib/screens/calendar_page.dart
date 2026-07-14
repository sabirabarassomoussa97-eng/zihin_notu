import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:zihin_notu/models/note.dart';
import 'package:zihin_notu/models/category.dart';
import 'package:zihin_notu/services/note_service.dart';
import 'package:zihin_notu/screens/note_detail_page.dart';
import 'package:zihin_notu/widgets/empty_state_widget.dart';

class CalendarPage extends StatefulWidget {
  final NoteService noteService;

  const CalendarPage({super.key, required this.noteService});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isDataChanged = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _navigateToNoteDetail(Note note) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteDetailPage(note: note, noteService: widget.noteService),
      ),
    );
    if (result == true) {
      setState(() {
        _isDataChanged = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = todayStart.add(const Duration(days: 1));
    final weekEnd = todayStart.add(const Duration(days: 7));

    // Get all notes with reminders
    final allNotes = widget.noteService.getAllNotes();
    final reminderNotes = allNotes.where((note) => note.hasReminder && note.reminderDateTime != null).toList();

    // Today
    final todayReminders = reminderNotes.where((n) {
      final dt = n.reminderDateTime!;
      return dt.isAfter(todayStart) && dt.isBefore(todayEnd);
    }).toList()..sort((a, b) => a.reminderDateTime!.compareTo(b.reminderDateTime!));

    // This Week (excluding today)
    final weekReminders = reminderNotes.where((n) {
      final dt = n.reminderDateTime!;
      return dt.isAfter(todayEnd) && dt.isBefore(weekEnd);
    }).toList()..sort((a, b) => a.reminderDateTime!.compareTo(b.reminderDateTime!));

    // Upcoming (after 7 days)
    final upcomingReminders = reminderNotes.where((n) {
      final dt = n.reminderDateTime!;
      return dt.isAfter(weekEnd);
    }).toList()..sort((a, b) => a.reminderDateTime!.compareTo(b.reminderDateTime!));

    // Past
    final pastReminders = reminderNotes.where((n) {
      final dt = n.reminderDateTime!;
      return dt.isBefore(todayStart);
    }).toList()..sort((a, b) => b.reminderDateTime!.compareTo(a.reminderDateTime!));

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && _isDataChanged) {
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.pop(context, _isDataChanged),
          ),
          title: Text(
            'Takvim & Hatırlatıcılar',
            style: theme.textTheme.titleLarge,
          ),
          bottom: TabBar(
            controller: _tabController,
            isScrollable: false,
            indicatorColor: theme.colorScheme.primary,
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            labelStyle: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
            unselectedLabelStyle: theme.textTheme.labelMedium,
            tabs: const [
              Tab(icon: Icon(Icons.today_rounded), text: 'Bugün'),
              Tab(icon: Icon(Icons.view_week_rounded), text: 'Bu Hafta'),
              Tab(icon: Icon(Icons.event_note_rounded), text: 'Yaklaşan'),
              Tab(icon: Icon(Icons.history_rounded), text: 'Geçmiş'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildReminderList(todayReminders, 'Bugün için hatırlatıcı bulunmuyor.'),
            _buildReminderList(weekReminders, 'Bu hafta için hatırlatıcı bulunmuyor.'),
            _buildReminderList(upcomingReminders, 'Yakın zamanda hatırlatıcı bulunmuyor.'),
            _buildReminderList(pastReminders, 'Geçmiş hatırlatıcı bulunmuyor.'),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderList(List<Note> notes, String emptyMessage) {
    if (notes.isEmpty) {
      return EmptyStateWidget(
        message: emptyMessage,
        icon: Icons.notifications_none_rounded,
      );
    }

    final theme = Theme.of(context);
    final dateFormat = DateFormat('d MMMM yyyy, HH:mm', 'tr_TR');

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: notes.length,
      itemBuilder: (context, index) {
        final note = notes[index];
        final category = Category.getCategoryById(note.category);

        return GestureDetector(
          onTap: () => _navigateToNoteDetail(note),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Icon
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(category.icon, color: category.color, size: 20),
                ),
                const SizedBox(width: 16),
                
                // Note Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        note.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: note.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        note.content,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      
                      // Reminder date & time
                      Row(
                        children: [
                          Icon(
                            Icons.alarm_rounded,
                            size: 14,
                            color: theme.colorScheme.secondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            dateFormat.format(note.reminderDateTime!),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
