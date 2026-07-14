import 'package:flutter/material.dart';
import 'package:zihin_notu/models/category.dart';
import 'package:zihin_notu/models/note.dart';
import 'package:zihin_notu/services/note_service.dart';
import 'package:zihin_notu/services/auth_service.dart';
import 'package:zihin_notu/widgets/category_chip.dart';
import 'package:zihin_notu/widgets/note_card.dart';
import 'package:zihin_notu/widgets/empty_state_widget.dart';
import 'package:zihin_notu/screens/add_note_page.dart';
import 'package:zihin_notu/screens/note_detail_page.dart';
import 'package:zihin_notu/screens/login_page.dart';
import 'package:zihin_notu/screens/settings_page.dart';
import 'package:zihin_notu/screens/calendar_page.dart';

class HomePage extends StatefulWidget {
  final String userId;

  const HomePage({super.key, required this.userId});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final NoteService _noteService;
  final TextEditingController _searchController = TextEditingController();
  
  String _selectedCategory = 'all';
  String? _selectedTag;
  List<Note> _displayedNotes = [];
  bool _isLoading = true;
  bool _isSearching = false;
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _noteService = NoteService(widget.userId);
    _initializeData();
  }

  Future<void> _initializeData() async {
    await _noteService.initialize();
    final authService = AuthService();
    final user = await authService.getCurrentUser();
    setState(() {
      if (user != null) {
        _userName = user.name;
      } else {
        _userName = widget.userId;
      }
      _displayedNotes = _noteService.getAllNotes();
      _isLoading = false;
    });
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Çıkış Yap'),
        content: const Text('Hesabınızdan çıkış yapmak istediğinize emin misiniz?'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Çıkış Yap',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final authService = AuthService();
      await authService.logout();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  void _filterNotes() {
    setState(() {
      List<Note> tempNotes = [];
      if (_isSearching && _searchController.text.isNotEmpty) {
        tempNotes = _noteService.searchNotes(_searchController.text);
      } else {
        tempNotes = _noteService.getNotesByCategory(_selectedCategory);
      }

      if (_selectedTag != null) {
        tempNotes = tempNotes.where((note) => note.tags.contains(_selectedTag)).toList();
      }
      
      _displayedNotes = tempNotes;
    });
  }

  void _onCategorySelected(String categoryId) {
    setState(() {
      _selectedCategory = categoryId;
      _selectedTag = null;
      _isSearching = false;
      _searchController.clear();
    });
    _filterNotes();
  }

  Future<void> _navigateToSettings() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => SettingsPage(noteService: _noteService)),
    );
    if (result == true) {
      _filterNotes();
    }
  }

  Future<void> _navigateToCalendar() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CalendarPage(noteService: _noteService)),
    );
    if (result == true) {
      _filterNotes();
    }
  }

  Set<String> _getAllUniqueTags() {
    final tags = <String>{};
    for (var note in _noteService.getAllNotes()) {
      tags.addAll(note.tags);
    }
    return tags;
  }

  Future<void> _navigateToAddNote() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AddNotePage(noteService: _noteService)),
    );
    if (result == true) _filterNotes();
  }

  Future<void> _navigateToNoteDetail(Note note) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => NoteDetailPage(note: note, noteService: _noteService)),
    );
    if (result == true) _filterNotes();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Zihin Notu',
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.calendar_today_rounded),
                                  tooltip: 'Takvim & Hatırlatıcılar',
                                  color: Theme.of(context).colorScheme.primary,
                                  onPressed: _navigateToCalendar,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.settings_rounded),
                                  tooltip: 'Ayarlar',
                                  color: Theme.of(context).colorScheme.primary,
                                  onPressed: _navigateToSettings,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.logout_rounded),
                                  tooltip: 'Çıkış Yap',
                                  color: Theme.of(context).colorScheme.error,
                                  onPressed: _handleLogout,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kullanıcı: $_userName',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sesli komutla not almanın keyfini çıkarın',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Notlarınızda ara...',
                              border: InputBorder.none,
                              icon: Icon(Icons.search_rounded, color: Theme.of(context).colorScheme.primary),
                              suffixIcon: _isSearching
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded),
                                      onPressed: () {
                                        setState(() {
                                          _searchController.clear();
                                          _isSearching = false;
                                        });
                                        _filterNotes();
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (value) {
                              setState(() => _isSearching = value.isNotEmpty);
                              _filterNotes();
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: Category.getAllCategories().map((category) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: CategoryChip(
                                  category: category,
                                  isSelected: _selectedCategory == category.id,
                                  onTap: () => _onCategorySelected(category.id),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        if (_getAllUniqueTags().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _getAllUniqueTags().map((tag) {
                                final isSelected = _selectedTag == tag;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    label: Text(tag),
                                    selected: isSelected,
                                    onSelected: (selected) {
                                      setState(() {
                                        _selectedTag = selected ? tag : null;
                                      });
                                      _filterNotes();
                                    },
                                    selectedColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                                    checkmarkColor: Theme.of(context).colorScheme.primary,
                                    backgroundColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.04),
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    labelStyle: TextStyle(
                                      color: isSelected 
                                          ? Theme.of(context).colorScheme.primary 
                                          : Theme.of(context).colorScheme.onSurface,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: _displayedNotes.isEmpty
                        ? EmptyStateWidget(
                            message: _isSearching 
                                ? 'Arama sonucu bulunamadı' 
                                : 'Henüz not yok\nYeni not eklemek için + butonuna basın',
                            icon: _isSearching ? Icons.search_off_rounded : Icons.note_add_rounded,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: _displayedNotes.length,
                            itemBuilder: (context, index) {
                              final note = _displayedNotes[index];
                              return NoteCard(
                                note: note,
                                onTap: () => _navigateToNoteDetail(note),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToAddNote,
        backgroundColor: Theme.of(context).colorScheme.primary,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          'Yeni Not',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
