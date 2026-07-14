import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zihin_notu/models/category.dart';
import 'package:zihin_notu/models/note.dart';
import 'package:zihin_notu/services/note_service.dart';
import 'package:zihin_notu/services/speech_service.dart';
import 'package:zihin_notu/services/reminder_service.dart';
import 'package:zihin_notu/services/title_generator_service.dart';
import 'package:zihin_notu/widgets/microphone_button.dart';
import 'package:zihin_notu/widgets/category_chip.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:zihin_notu/services/firebase_service.dart';

enum MicMode { transcribe, record }

class AddNotePage extends StatefulWidget {
  final NoteService noteService;

  const AddNotePage({super.key, required this.noteService});

  @override
  State<AddNotePage> createState() => _AddNotePageState();
}

class _AddNotePageState extends State<AddNotePage> {
  MicMode _micMode = MicMode.transcribe;
  final SpeechService _speechService = SpeechService();
  final ReminderService _reminderService = ReminderService();
  final TitleGeneratorService _titleGenerator = TitleGeneratorService();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _tagController = TextEditingController();
  
  bool _isListening = false;
  String _selectedCategory = 'kisisel';
  bool _hasReminder = false;
  DateTime? _reminderDateTime;
  bool _userManuallySelectedCategory = false;
  final List<String> _tags = [];
  
  String? _recordedAudioPath;
  int? _recordedAudioDurationMs;
  DateTime? _recordingStartTime;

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

  @override
  void initState() {
    super.initState();
    _reminderService.initialize();
  }

  Future<bool> _checkAndRequestPermissions() async {
    final hasPermissions = await _speechService.hasPermissions();
    if (hasPermissions) return true;

    final isPermanentlyDenied = await _speechService.isPermanentlyDenied();
    if (isPermanentlyDenied) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('🎙️ İzinler Gerekli'),
            content: const Text(
              'Sesli not alabilmek için mikrofon ve ses tanıma izinlerine ihtiyaç duyulmaktadır. '
              'Lütfen cihaz ayarlarından bu izinleri etkinleştirin.'
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await openAppSettings();
                },
                child: const Text('Ayarları Aç'),
              ),
            ],
          ),
        );
      }
      return false;
    }

    final granted = await _speechService.requestPermissions();
    if (!granted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎙️ İzin verilmedi. Sesli not almak için izinler gereklidir.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
    }
    return granted;
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      if (_micMode == MicMode.transcribe) {
        await _speechService.stopListening();
        setState(() {
          _isListening = false;
        });
        _generateTitle();
      } else {
        String? audioPath;
        int durationMs = 0;
        try {
          audioPath = await _audioRecorder.stop();
          if (_recordingStartTime != null) {
            durationMs = DateTime.now().difference(_recordingStartTime!).inMilliseconds;
          }
        } catch (e) {
          debugPrint('Error stopping audio recorder: $e');
        }

        setState(() {
          _isListening = false;
          _recordedAudioPath = audioPath;
          _recordedAudioDurationMs = durationMs > 0 ? durationMs : null;
        });

        if (audioPath != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('🎙️ Ses kaydı alındı (${(durationMs / 1000).toStringAsFixed(1)} sn)'),
              duration: const Duration(seconds: 2),
              backgroundColor: Theme.of(context).colorScheme.primary,
            ),
          );
        }
      }
    } else {
      final hasPermission = await _checkAndRequestPermissions();
      if (!hasPermission) return;

      if (_micMode == MicMode.transcribe) {
        final started = await _speechService.startListening(
          onResult: (text) {
            setState(() {
              _contentController.text = text;
              if (!_userManuallySelectedCategory) {
                _selectedCategory = _titleGenerator.predictCategory(text);
              }
            });
          },
        );

        if (!started) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎙️ Ses tanıma başlatılamadı. Lütfen mikrofon ve ses tanıma izinlerini kontrol edin.'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
          return;
        }

        setState(() {
          _isListening = true;
          _recordedAudioPath = null;
          _recordedAudioDurationMs = null;
        });
      } else {
        final hasRecorderPermission = await _audioRecorder.hasPermission();
        if (!hasRecorderPermission) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎙️ Ses kaydı izni verilmedi.'),
                backgroundColor: Colors.orangeAccent,
              ),
            );
          }
          return;
        }

        try {
          final directory = await getApplicationDocumentsDirectory();
          final path = '${directory.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
          _recordingStartTime = DateTime.now();
          await _audioRecorder.start(const RecordConfig(), path: path);
          setState(() {
            _isListening = true;
          });
        } catch (e) {
          debugPrint('Error starting audio recorder: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎙️ Ses kaydı başlatılamadı.'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        }
      }
    }
  }

  void _generateTitle() {
    if (_contentController.text.trim().isEmpty) return;
    
    final suggestedTitle = _titleGenerator.generateTitle(
      _contentController.text,
      category: _selectedCategory,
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

  Future<void> _selectReminderDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(hours: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: Theme.of(context).colorScheme.primary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (date == null) return;

    if (!mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: Theme.of(context).colorScheme.primary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (time == null) return;

    setState(() {
      _reminderDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      _hasReminder = true;
    });
  }

  Future<void> _saveNote() async {
    if (_contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen not içeriği girin')),
      );
      return;
    }

    String? cloudAudioUrl = _recordedAudioPath;

    // If there is a recorded audio file and it's a local file path, upload it first
    if (_recordedAudioPath != null && !_recordedAudioPath!.startsWith('http')) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Ses dosyası buluta yükleniyor...'),
                ],
              ),
            ),
          ),
        ),
      );

      try {
        final firebaseService = FirebaseService();
        final uploadUrl = await firebaseService.uploadAudio(
          _recordedAudioPath!,
          widget.noteService.userId,
        );

        if (mounted) {
          Navigator.pop(context); // Dismiss loading dialog
        }

        if (uploadUrl != null) {
          cloudAudioUrl = uploadUrl;
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎙️ Ses dosyası buluta yüklenemedi. Not yerel olarak kaydedildi.'),
                backgroundColor: Colors.orangeAccent,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context); // Dismiss loading dialog
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🎙️ Ses dosyası buluta yüklenemedi. Not yerel olarak kaydedildi.'),
              backgroundColor: Colors.orangeAccent,
            ),
          );
        }
      }
    }

    // Başlık yoksa otomatik üret
    String finalTitle = _titleController.text.trim();
    if (finalTitle.isEmpty) {
      finalTitle = _titleGenerator.generateTitle(
        _contentController.text,
        category: _selectedCategory,
      );
    }

    final content = _contentController.text.trim();
    final noteId = 'note_${DateTime.now().millisecondsSinceEpoch}';

    final note = Note(
      id: noteId,
      userId: widget.noteService.userId,
      title: finalTitle,
      content: content,
      category: _selectedCategory,
      hasReminder: _hasReminder,
      reminderDateTime: _reminderDateTime,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      tags: _tags,
      audioPath: cloudAudioUrl,
      audioDurationMs: _recordedAudioDurationMs,
    );

    await widget.noteService.addNote(note);

    if (_hasReminder && _reminderDateTime != null) {
      await _reminderService.scheduleReminder(
        id: noteId.hashCode,
        title: 'Not Hatırlatıcısı',
        body: note.title,
        scheduledDate: _reminderDateTime!,
      );
    }

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  Widget _buildModeSelectorButton({
    required MicMode mode,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _micMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() {
          _micMode = mode;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 8,
                    spreadRadius: 1,
                  )
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected
                        ? Theme.of(context).colorScheme.onPrimary
                        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Yeni Not',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: [
          TextButton(
            onPressed: _saveNote,
            child: Text(
              'Kaydet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Column(
                children: [
                  MicrophoneButton(
                    isListening: _isListening,
                    onPressed: _toggleListening,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isListening ? 'Dinleniyor...' : 'Konuşmaya başlamak için dokun',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: _isListening 
                          ? Theme.of(context).colorScheme.secondary 
                          : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      fontWeight: _isListening ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _isListening ? 0.5 : 1.0,
                    child: IgnorePointer(
                      ignoring: _isListening,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildModeSelectorButton(
                              mode: MicMode.transcribe,
                              label: 'Yazıya Dönüştür',
                              icon: Icons.translate_rounded,
                            ),
                            const SizedBox(width: 4),
                            _buildModeSelectorButton(
                              mode: MicMode.record,
                              label: 'Ses Kaydet',
                              icon: Icons.mic_rounded,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!_isListening && _recordedAudioPath != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.audiotrack_rounded, color: Theme.of(context).colorScheme.primary, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'Ses kaydı ekte: ${(_recordedAudioDurationMs! / 1000).toStringAsFixed(1)} sn',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        hintText: 'Başlık (otomatik üretilecek)',
                        border: InputBorder.none,
                        hintStyle: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _generateTitle,
                    tooltip: 'Başlık öner',
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                controller: _contentController,
                maxLines: 8,
                decoration: InputDecoration(
                  hintText: 'Notunuzu buraya yazın veya sesli kaydedin...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                ),
                style: Theme.of(context).textTheme.bodyLarge,
                onChanged: (text) {
                  // Kullanıcı yazarken otomatik kategori tahmin et ve seç
                  if (!_userManuallySelectedCategory) {
                    final predictedCat = _titleGenerator.predictCategory(text);
                    if (predictedCat != _selectedCategory) {
                      setState(() {
                        _selectedCategory = predictedCat;
                      });
                    }
                  }

                  // Kullanıcı yazarken otomatik başlık öner (debounce ile)
                  if (text.length > 20 && _titleController.text.isEmpty) {
                    Future.delayed(const Duration(milliseconds: 500), () {
                      if (mounted && _contentController.text == text) {
                        _generateTitle();
                      }
                    });
                  }
                },
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Kategori',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: Category.getAllCategories()
                  .where((cat) => cat.id != 'all')
                  .map((category) {
                return CategoryChip(
                  category: category,
                  isSelected: _selectedCategory == category.id,
                  onTap: () {
                    setState(() {
                      _selectedCategory = category.id;
                      _userManuallySelectedCategory = true;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            Text(
              'Etiketler',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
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
              const SizedBox(height: 12),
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
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _hasReminder 
                      ? Theme.of(context).colorScheme.primary 
                      : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.notifications_active_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hatırlatıcı',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_hasReminder && _reminderDateTime != null)
                          Text(
                            '${_reminderDateTime!.day}/${_reminderDateTime!.month}/${_reminderDateTime!.year} - ${_reminderDateTime!.hour}:${_reminderDateTime!.minute.toString().padLeft(2, '0')}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _selectReminderDateTime,
                    child: Text(_hasReminder ? 'Düzenle' : 'Ekle'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _contentController.dispose();
    _titleController.dispose();
    _tagController.dispose();
    _speechService.stopListening();
    _audioRecorder.dispose();
    super.dispose();
  }
}
