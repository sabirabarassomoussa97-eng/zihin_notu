import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:zihin_notu/models/category.dart';
import 'package:zihin_notu/models/note.dart';
import 'package:zihin_notu/services/note_service.dart';
import 'package:zihin_notu/services/reminder_service.dart';
import 'package:zihin_notu/services/title_generator_service.dart';
import 'package:zihin_notu/services/note_assistant_service.dart';

class NoteDetailPage extends StatefulWidget {
  final Note note;
  final NoteService noteService;

  const NoteDetailPage({
    super.key,
    required this.note,
    required this.noteService,
  });

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  final ReminderService _reminderService = ReminderService();
  final TitleGeneratorService _titleGenerator = TitleGeneratorService();
  final NoteAssistantService _noteAssistant = NoteAssistantService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  late TextEditingController _contentController;
  late TextEditingController _titleController;
  late TextEditingController _tagController;
  late Note _currentNote;
  bool _isEditing = false;
  late List<String> _tags;
  String _assistantTab = 'summary';
  final Map<String, bool> _completedTodos = {};

  PlayerState _playerState = PlayerState.stopped;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;
  double _playbackRate = 1.0;

  @override
  void initState() {
    super.initState();
    _currentNote = widget.note;
    _contentController = TextEditingController(text: _currentNote.content);
    _titleController = TextEditingController(text: _currentNote.title);
    _tagController = TextEditingController();
    _tags = List<String>.from(_currentNote.tags);
    _reminderService.initialize();

    if (_currentNote.audioDurationMs != null) {
      _audioDuration = Duration(milliseconds: _currentNote.audioDurationMs!);
    }

    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _playerState = state;
        });
      }
    });

    _audioPlayer.onDurationChanged.listen((duration) {
      if (mounted) {
        setState(() {
          _audioDuration = duration;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((position) {
      if (mounted) {
        setState(() {
          _audioPosition = position;
        });
      }
    });
  }

  void _addTag() {
    String tag = _tagController.text.trim();
    if (tag.isEmpty) return;
    if (!tag.startsWith('#')) {
      tag = '#$tag';
    }
    if (!_tags.contains(tag)) {
      setState(() {
        _tags.add(tag);
        _tagController.clear();
      });
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
    });
  }

  void _generateTitle() {
    if (_contentController.text.trim().isEmpty) return;
    
    final suggestedTitle = _titleGenerator.generateTitle(
      _contentController.text,
      category: _currentNote.category,
    );
    
    setState(() {
      _titleController.text = suggestedTitle;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✨ Başlık önerisi: "$suggestedTitle"'),
        duration: const Duration(seconds: 2),
        backgroundColor: Theme.of(context).colorScheme.secondary,
      ),
    );
  }

  Future<void> _togglePinned() async {
    await widget.noteService.togglePinned(_currentNote.id);
    setState(() {
      _currentNote = _currentNote.copyWith(isPinned: !_currentNote.isPinned);
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_currentNote.isPinned ? 'Not sabitlendi' : 'Sabitleme kaldırıldı'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _toggleFavorite() async {
    await widget.noteService.toggleFavorite(_currentNote.id);
    setState(() {
      _currentNote = _currentNote.copyWith(isFavorite: !_currentNote.isFavorite);
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_currentNote.isFavorite ? 'Favorilere eklendi' : 'Favorilerden çıkarıldı'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _toggleComplete() async {
    await widget.noteService.toggleComplete(_currentNote.id);
    setState(() {
      _currentNote = _currentNote.copyWith(isCompleted: !_currentNote.isCompleted);
    });
  }

  Future<void> _saveChanges() async {
    if (_contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not içeriği boş olamaz')),
      );
      return;
    }

    String finalTitle = _titleController.text.trim();
    if (finalTitle.isEmpty) {
      finalTitle = _titleGenerator.generateTitle(
        _contentController.text,
        category: _currentNote.category,
      );
    }

    final updatedNote = _currentNote.copyWith(
      title: finalTitle,
      content: _contentController.text.trim(),
      updatedAt: DateTime.now(),
      tags: _tags,
    );

    await widget.noteService.updateNote(updatedNote);
    setState(() {
      _currentNote = updatedNote;
      _isEditing = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not güncellendi')),
      );
    }
  }

  Future<void> _deleteNote() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Not Silinsin mi?'),
        content: const Text('Bu işlem geri alınamaz.'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Sil',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (_currentNote.hasReminder) {
        await _reminderService.cancelReminder(_currentNote.id.hashCode);
      }
      await widget.noteService.deleteNote(_currentNote.id);
      if (mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = Category.getCategoryById(_currentNote.category);
    final dateFormat = DateFormat('d MMMM yyyy, HH:mm', 'tr_TR');

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context, true),
        ),
        actions: [
          if (!_isEditing) ...[
            IconButton(
              icon: Icon(
                _currentNote.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                color: _currentNote.isPinned ? Theme.of(context).colorScheme.primary : null,
              ),
              onPressed: _togglePinned,
              tooltip: _currentNote.isPinned ? 'Sabitlemeyi Kaldır' : 'Sabitle',
            ),
            IconButton(
              icon: Icon(
                _currentNote.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                color: _currentNote.isFavorite ? Colors.amber : null,
              ),
              onPressed: _toggleFavorite,
              tooltip: _currentNote.isFavorite ? 'Favorilerden Çıkar' : 'Favorilere Ekle',
            ),
          ],
          if (_isEditing)
            TextButton(
              onPressed: _saveChanges,
              child: Text(
                'Kaydet',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => setState(() => _isEditing = true),
            ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _deleteNote,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(category.icon, color: category.color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _isEditing
                          ? Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _titleController,
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      hintText: 'Başlık',
                                    ),
                                    style: Theme.of(context).textTheme.headlineSmall,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.auto_awesome),
                                  onPressed: _generateTitle,
                                  tooltip: 'Başlık öner',
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ],
                            )
                          : Text(
                              _currentNote.title,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                decoration: _currentNote.isCompleted ? TextDecoration.lineThrough : null,
                              ),
                            ),
                      const SizedBox(height: 4),
                      Text(
                        category.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: category.color,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Icons.access_time_rounded, size: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
                const SizedBox(width: 8),
                Text(
                  'Oluşturuldu: ${dateFormat.format(_currentNote.createdAt)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
            if (_currentNote.hasReminder && _currentNote.reminderDateTime != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.notifications_active_rounded, size: 16, color: Theme.of(context).colorScheme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'Hatırlatıcı: ${dateFormat.format(_currentNote.reminderDateTime!)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ],
            if (_isEditing) ...[
              const SizedBox(height: 16),
              Text(
                'Etiketler',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _tagController,
                        decoration: const InputDecoration(
                          hintText: 'Etiket ekle (örn: #acil)',
                          border: InputBorder.none,
                        ),
                        onSubmitted: (value) => _addTag(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_rounded),
                      color: Theme.of(context).colorScheme.primary,
                      onPressed: _addTag,
                    ),
                  ],
                ),
              ),
              if (_tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _tags.map((tag) {
                    return Chip(
                      label: Text(tag),
                      deleteIcon: const Icon(Icons.close_rounded, size: 16),
                      onDeleted: () => _removeTag(tag),
                      backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    );
                  }).toList(),
                ),
              ],
            ] else ...[
              if (_currentNote.tags.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _currentNote.tags.map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
            if (!_isEditing) _buildAudioPlayerSection(context),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
              ),
              child: _isEditing
                  ? TextField(
                      controller: _contentController,
                      maxLines: null,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Not içeriği...',
                      ),
                      style: Theme.of(context).textTheme.bodyLarge,
                      autofocus: true,
                    )
                  : SelectableText(
                      _currentNote.content,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6),
                    ),
            ),
            if (!_isEditing) _buildAssistantPanel(context),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _toggleComplete,
                icon: Icon(
                  _currentNote.isCompleted ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
                ),
                label: Text(_currentNote.isCompleted ? 'Tamamlandı' : 'Tamamla'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  side: BorderSide(
                    color: _currentNote.isCompleted 
                        ? Theme.of(context).colorScheme.tertiary 
                        : Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                  foregroundColor: _currentNote.isCompleted 
                      ? Theme.of(context).colorScheme.tertiary 
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssistantPanel(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    // Generate data from assistant service
    final summary = _noteAssistant.generateSummary(_currentNote.content);
    final suggestions = _noteAssistant.suggestAlternativeTitles(
      _currentNote.content, 
      category: _currentNote.category
    );
    final todos = _noteAssistant.extractTodos(_currentNote.content);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded, 
              color: theme.colorScheme.primary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              '✨ Yapay Zeka Zihin Asistanı',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          color: theme.colorScheme.primary.withValues(alpha: isDark ? 0.08 : 0.04),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: theme.colorScheme.primary.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tab Selection Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildAssistantTabButton('summary', 'Özet', Icons.summarize_outlined),
                    _buildAssistantTabButton('titles', 'Başlıklar', Icons.title_rounded),
                    _buildAssistantTabButton('todos', 'Yapılacaklar', Icons.playlist_add_check_rounded),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                ),
                const SizedBox(height: 16),
                
                // Tab content rendering
                if (_assistantTab == 'summary') ...[
                  Text(
                    summary,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  if (summary != 'Not içeriği boş.' && !summary.startsWith('Not özetlenemeyecek kadar kısa')) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Özeti Kopyala'),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.primary,
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: summary));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Özet panoya kopyalandı!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ] else if (_assistantTab == 'titles') ...[
                  Text(
                    'Notunuz için alternatif başlıklar (Uygulamak için birine dokunun):',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...suggestions.map((titleSuggestion) {
                    final isCurrentTitle = _currentNote.title == titleSuggestion;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: InkWell(
                        onTap: isCurrentTitle ? null : () async {
                          final updatedNote = _currentNote.copyWith(
                            title: titleSuggestion,
                            updatedAt: DateTime.now(),
                          );
                          await widget.noteService.updateNote(updatedNote);
                          setState(() {
                            _currentNote = updatedNote;
                            _titleController.text = titleSuggestion;
                          });
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Başlık güncellendi: "$titleSuggestion"'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: isCurrentTitle 
                                ? theme.colorScheme.primary.withValues(alpha: 0.1)
                                : theme.colorScheme.onSurface.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isCurrentTitle 
                                  ? theme.colorScheme.primary.withValues(alpha: 0.3)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isCurrentTitle ? Icons.check_circle_rounded : Icons.circle_outlined,
                                color: isCurrentTitle ? theme.colorScheme.primary : theme.colorScheme.onSurface.withValues(alpha: 0.3),
                                size: 18,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  titleSuggestion,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: isCurrentTitle ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ] else if (_assistantTab == 'todos') ...[
                  if (todos.isEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      child: Center(
                        child: Text(
                          'Nottan yapılacak bir görev tespit edilemedi.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    ...todos.map((todo) {
                      final isCompleted = _completedTodos[todo] ?? false;
                      return CheckboxListTile(
                        value: isCompleted,
                        title: Text(
                          todo,
                          style: TextStyle(
                            decoration: isCompleted ? TextDecoration.lineThrough : null,
                            color: isCompleted ? theme.colorScheme.onSurface.withValues(alpha: 0.5) : null,
                          ),
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        activeColor: theme.colorScheme.primary,
                        onChanged: (val) {
                          setState(() {
                            _completedTodos[todo] = val ?? false;
                          });
                        },
                      );
                    }),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Görev Listesini Kopyala'),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.primary,
                        ),
                        onPressed: () {
                          final buffer = StringBuffer();
                          for (var todo in todos) {
                            final isChecked = _completedTodos[todo] ?? false;
                            buffer.writeln(isChecked ? '[x] $todo' : '[ ] $todo');
                          }
                          Clipboard.setData(ClipboardData(text: buffer.toString()));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Görev listesi panoya kopyalandı!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssistantTabButton(String tab, String label, IconData icon) {
    final theme = Theme.of(context);
    final isSelected = _assistantTab == tab;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.0),
        child: InkWell(
          onTap: () {
            setState(() {
              _assistantTab = tab;
            });
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? theme.colorScheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? Colors.white : theme.colorScheme.primary,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected ? Colors.white : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAudioPlayerSection(BuildContext context) {
    final theme = Theme.of(context);

    if (_currentNote.audioPath == null) return const SizedBox.shrink();

    // Format position and duration
    String formatTime(Duration duration) {
      String twoDigits(int n) => n.toString().padLeft(2, '0');
      final minutes = twoDigits(duration.inMinutes.remainder(60));
      final seconds = twoDigits(duration.inSeconds.remainder(60));
      return '$minutes:$seconds';
    }

    final isPlaying = _playerState == PlayerState.playing;
    final totalDuration = _audioDuration.inMilliseconds > 0 
        ? _audioDuration 
        : Duration(milliseconds: _currentNote.audioDurationMs ?? 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(
          '🎙️ Orijinal Ses Kaydı',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    // Play / Pause Button
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      onPressed: () async {
                        if (isPlaying) {
                          await _audioPlayer.pause();
                        } else {
                          try {
                            final path = _currentNote.audioPath!;
                            final Source source = (path.startsWith('http://') || path.startsWith('https://'))
                                ? UrlSource(path)
                                : DeviceFileSource(path);
                            await _audioPlayer.play(source);
                            await _audioPlayer.setPlaybackRate(_playbackRate);
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Ses dosyası oynatılamadı. Silinmiş veya taşınmış olabilir.')),
                              );
                            }
                          }
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    // Elapsed Time / Total Time
                    Text(
                      '${formatTime(_audioPosition)} / ${formatTime(totalDuration)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    // Playback Rate Button
                    DropdownButton<double>(
                      value: _playbackRate,
                      underline: const SizedBox.shrink(),
                      icon: Icon(Icons.speed_rounded, color: theme.colorScheme.primary, size: 18),
                      alignment: Alignment.center,
                      borderRadius: BorderRadius.circular(12),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                      items: const [
                        DropdownMenuItem(value: 1.0, child: Text('1.0x')),
                        DropdownMenuItem(value: 1.5, child: Text('1.5x')),
                        DropdownMenuItem(value: 2.0, child: Text('2.0x')),
                      ],
                      onChanged: (val) async {
                        if (val != null) {
                          setState(() {
                            _playbackRate = val;
                          });
                          await _audioPlayer.setPlaybackRate(val);
                        }
                      },
                    ),
                  ],
                ),
                // Slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    min: 0.0,
                    max: totalDuration.inMilliseconds.toDouble(),
                    value: _audioPosition.inMilliseconds.toDouble().clamp(0.0, totalDuration.inMilliseconds.toDouble()),
                    activeColor: theme.colorScheme.primary,
                    inactiveColor: theme.colorScheme.primary.withValues(alpha: 0.2),
                    onChanged: (value) async {
                      final duration = Duration(milliseconds: value.toInt());
                      await _audioPlayer.seek(duration);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _contentController.dispose();
    _titleController.dispose();
    _tagController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }
}
