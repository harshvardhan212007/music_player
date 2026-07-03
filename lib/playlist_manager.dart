import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

class AppTheme {
  final String name;
  final Color primary;
  final Color secondary;
  final Color background;
  final Color surface;
  final List<Color> metallicColors;
  final List<double> stops;

  const AppTheme({
    required this.name,
    required this.primary,
    required this.secondary,
    required this.background,
    required this.surface,
    required this.metallicColors,
    required this.stops,
  });
}

class PlaylistManager {
  // Singleton pattern
  static final PlaylistManager _instance = PlaylistManager._internal();
  factory PlaylistManager() => _instance;
  PlaylistManager._internal() {
    _loadData();
  }

  List<int> _favorites = [];
  Map<String, List<int>> _playlists = {};
  Map<String, String> _customLyrics = {};
  int _activeThemeIndex = 0; // Default: Classic Aqua

  List<int> get favorites => _favorites;
  Map<String, List<int>> get playlists => _playlists;
  int get activeThemeIndex => _activeThemeIndex;

  // Static list of themes
  static const List<AppTheme> themes = [
    AppTheme(
      name: "Platinum Silver",
      primary: Color(0xFFE0E0E0),
      secondary: Color(0xFF9E9E9E),
      background: Color(0xFF000000),
      surface: Color(0xFF161719),
      metallicColors: [
        Color(0xFF8F8F8F),
        Color(0xFFF3F3F3),
        Color(0xFF8F8F8F),
        Color(0xFFF3F3F3),
        Color(0xFF5A5A5A),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Champagne Gold",
      primary: Color(0xFFF1C40F),
      secondary: Color(0xFFB7950B),
      background: Color(0xFF000000),
      surface: Color(0xFF1E1C12),
      metallicColors: [
        Color(0xFFBF953F),
        Color(0xFFFCF6BA),
        Color(0xFFB38728),
        Color(0xFFFBF5B7),
        Color(0xFFAA771C),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Rose Gold",
      primary: Color(0xFFB76E79),
      secondary: Color(0xFF914F58),
      background: Color(0xFF000000),
      surface: Color(0xFF221A1C),
      metallicColors: [
        Color(0xFFB76E79),
        Color(0xFFE8C5C8),
        Color(0xFFB76E79),
        Color(0xFFF1D1D4),
        Color(0xFF914F58),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Gunmetal Steel",
      primary: Color(0xFF4A4E52),
      secondary: Color(0xFF2C3E50),
      background: Color(0xFF000000),
      surface: Color(0xFF111315),
      metallicColors: [
        Color(0xFF2C3E50),
        Color(0xFF000000),
        Color(0xFF2C3E50),
        Color(0xFF0F2027),
        Color(0xFF203A43),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Obsidian Chrome",
      primary: Color(0xFF383C44),
      secondary: Color(0xFF0F1012),
      background: Color(0xFF000000),
      surface: Color(0xFF0C0D0F),
      metallicColors: [
        Color(0xFF0F1012),
        Color(0xFF383C44),
        Color(0xFF0F1012),
        Color(0xFF383C44),
        Color(0xFF050505),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Carbon Fiber",
      primary: Color(0xFF2D3238),
      secondary: Color(0xFF1A1D20),
      background: Color(0xFF000000),
      surface: Color(0xFF0F1011),
      metallicColors: [
        Color(0xFF1A1D20),
        Color(0xFF2D3238),
        Color(0xFF1A1D20),
        Color(0xFF2D3238),
        Color(0xFF0D0E0F),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Bronze Patina",
      primary: Color(0xFFCD7F32),
      secondary: Color(0xFF805A36),
      background: Color(0xFF000000),
      surface: Color(0xFF1C150F),
      metallicColors: [
        Color(0xFF805A36),
        Color(0xFFE3B484),
        Color(0xFF805A36),
        Color(0xFFE3B484),
        Color(0xFF4A321A),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Emerald Malachite",
      primary: Color(0xFF00E676),
      secondary: Color(0xFF004B23),
      background: Color(0xFF000000),
      surface: Color(0xFF0A130E),
      metallicColors: [
        Color(0xFF004B23),
        Color(0xFF00E676),
        Color(0xFF004B23),
        Color(0xFF00E676),
        Color(0xFF001F0F),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Royal Sapphire",
      primary: Color(0xFF2979FF),
      secondary: Color(0xFF0F2027),
      background: Color(0xFF000000),
      surface: Color(0xFF0A111A),
      metallicColors: [
        Color(0xFF0F2027),
        Color(0xFF2C5364),
        Color(0xFF0F2027),
        Color(0xFF2C5364),
        Color(0xFF070F14),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Ruby Chrome",
      primary: Color(0xFFFF1744),
      secondary: Color(0xFF800000),
      background: Color(0xFF000000),
      surface: Color(0xFF1E0A0C),
      metallicColors: [
        Color(0xFF800000),
        Color(0xFFFF1744),
        Color(0xFF800000),
        Color(0xFFFF1744),
        Color(0xFF3F0000),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Anodized Blue",
      primary: Color(0xFF00E5FF),
      secondary: Color(0xFF003973),
      background: Color(0xFF000000),
      surface: Color(0xFF0A1C24),
      metallicColors: [
        Color(0xFF003973),
        Color(0xFFE5E5BE),
        Color(0xFF003973),
        Color(0xFFE5E5BE),
        Color(0xFF001F3F),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
    AppTheme(
      name: "Liquid Mercury",
      primary: Color(0xFFFFFFFF),
      secondary: Color(0xFF4B4F56),
      background: Color(0xFF000000),
      surface: Color(0xFF1A1C1F),
      metallicColors: [
        Color(0xFF4B4F56),
        Color(0xFFE9EBEE),
        Color(0xFF4B4F56),
        Color(0xFFE9EBEE),
        Color(0xFF282B30),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    ),
  ];

  AppTheme get currentTheme => themes[_activeThemeIndex];

  // Rx streams to broadcast changes to UI
  final BehaviorSubject<List<int>> _favoritesSubject = BehaviorSubject<List<int>>.seeded([]);
  Stream<List<int>> get favoritesStream => _favoritesSubject.stream;

  final BehaviorSubject<Map<String, List<int>>> _playlistsSubject = BehaviorSubject<Map<String, List<int>>>.seeded({});
  Stream<Map<String, List<int>>> get playlistsStream => _playlistsSubject.stream;

  final BehaviorSubject<AppTheme> _themeSubject = BehaviorSubject<AppTheme>.seeded(themes[0]);
  Stream<AppTheme> get themeStream => _themeSubject.stream;

  Future<File> get _localFile async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/playlists.json');
  }

  Future<void> _loadData() async {
    try {
      final file = await _localFile;
      if (!await file.exists()) {
        _favorites = [];
        _playlists = {};
        _activeThemeIndex = 0;
        _favoritesSubject.add(_favorites);
        _playlistsSubject.add(_playlists);
        _themeSubject.add(themes[0]);
        return;
      }

      final contents = await file.readAsString();
      final Map<String, dynamic> json = jsonDecode(contents);

      _favorites = List<int>.from(json['favorites'] ?? []);
      _playlists = {};
      
      final Map<String, dynamic> rawPlaylists = json['playlists'] ?? {};
      rawPlaylists.forEach((key, value) {
        _playlists[key] = List<int>.from(value);
      });

      _customLyrics = {};
      final Map<String, dynamic> rawLyrics = json['lyrics'] ?? {};
      rawLyrics.forEach((key, value) {
        _customLyrics[key] = value.toString();
      });

      _activeThemeIndex = json['themeIndex'] ?? 0;
      if (_activeThemeIndex < 0 || _activeThemeIndex >= themes.length) {
        _activeThemeIndex = 0;
      }

      _favoritesSubject.add(_favorites);
      _playlistsSubject.add(_playlists);
      _themeSubject.add(themes[_activeThemeIndex]);
    } catch (e) {
      print("Error loading playlist data: $e");
    }
  }

  Future<void> _saveData() async {
    try {
      final file = await _localFile;
      final data = {
        'favorites': _favorites,
        'playlists': _playlists,
        'lyrics': _customLyrics,
        'themeIndex': _activeThemeIndex,
      };
      await file.writeAsString(jsonEncode(data));
      _favoritesSubject.add(_favorites);
      _playlistsSubject.add(_playlists);
      _themeSubject.add(themes[_activeThemeIndex]);
    } catch (e) {
      print("Error saving playlist data: $e");
    }
  }

  // --- Favorites Management ---
  
  bool isFavorite(int songId) {
    return _favorites.contains(songId);
  }

  Future<void> toggleFavorite(int songId) async {
    if (_favorites.contains(songId)) {
      _favorites.remove(songId);
    } else {
      _favorites.add(songId);
    }
    await _saveData();
  }

  // --- Playlist Management ---

  Future<void> createPlaylist(String name) async {
    if (name.trim().isEmpty) return;
    if (!_playlists.containsKey(name)) {
      _playlists[name] = [];
      await _saveData();
    }
  }

  Future<void> deletePlaylist(String name) async {
    if (_playlists.containsKey(name)) {
      _playlists.remove(name);
      await _saveData();
    }
  }

  Future<void> addSongToPlaylist(String playlistName, int songId) async {
    if (_playlists.containsKey(playlistName)) {
      final list = _playlists[playlistName]!;
      if (!list.contains(songId)) {
        list.add(songId);
        await _saveData();
      }
    }
  }

  Future<void> removeSongFromPlaylist(String playlistName, int songId) async {
    if (_playlists.containsKey(playlistName)) {
      final list = _playlists[playlistName]!;
      if (list.contains(songId)) {
        list.remove(songId);
        await _saveData();
      }
    }
  }

  Future<void> reorderPlaylistSongs(String name, int oldIndex, int newIndex) async {
    if (_playlists.containsKey(name)) {
      final list = _playlists[name]!;
      final item = list.removeAt(oldIndex);
      list.insert(newIndex, item);
      await _saveData();
    }
  }

  // --- Custom Lyrics Management ---
  
  String? getCustomLyrics(int songId) {
    return _customLyrics[songId.toString()];
  }

  Future<void> saveCustomLyrics(int songId, String lyrics) async {
    if (lyrics.trim().isEmpty) {
      _customLyrics.remove(songId.toString());
    } else {
      _customLyrics[songId.toString()] = lyrics;
    }
    await _saveData();
  }

  // --- Theme Management ---

  Future<void> setTheme(int index) async {
    if (index >= 0 && index < themes.length) {
      _activeThemeIndex = index;
      await _saveData();
    }
  }
}

class MetallicContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double borderWidth;
  final bool isHighlighted;
  final AppTheme theme;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final BoxShape shape;
  final double? width;
  final double? height;

  const MetallicContainer({
    super.key,
    required this.child,
    required this.theme,
    this.borderRadius = 16,
    this.borderWidth = 1.0,
    this.isHighlighted = false,
    this.margin,
    this.padding,
    this.shape = BoxShape.rectangle,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final borderGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isHighlighted
          ? theme.metallicColors
          : [Colors.white30, Colors.black45],
      stops: isHighlighted ? theme.stops : null,
    );

    final surfaceGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        theme.surface,
        Color.alphaBlend(theme.primary.withOpacity(isHighlighted ? 0.12 : 0.04), theme.surface),
      ],
    );

    return Container(
      width: width,
      height: height,
      margin: margin,
      padding: EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: shape == BoxShape.circle ? null : BorderRadius.circular(borderRadius),
        gradient: borderGradient,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isHighlighted ? 0.4 : 0.25),
            blurRadius: isHighlighted ? 10 : 6,
            offset: Offset(0, isHighlighted ? 4 : 2),
          ),
        ],
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          shape: shape,
          borderRadius: shape == BoxShape.circle ? null : BorderRadius.circular(borderRadius - borderWidth),
          gradient: surfaceGradient,
        ),
        child: child,
      ),
    );
  }
}

