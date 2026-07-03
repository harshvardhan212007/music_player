import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:just_audio/just_audio.dart';
import 'audio_handler.dart';
import 'player_screen.dart';
import 'playlist_manager.dart';
import 'queue_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> with SingleTickerProviderStateMixin {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  final AudioHandler _audioHandler = AudioHandler();
  final PlaylistManager _playlistManager = PlaylistManager();
  
  late TabController _tabController;
  List<SongModel> _allSongs = [];
  List<SongModel> _filteredSongs = [];
  String _searchQuery = "";
  bool _isSearching = false;

  Future<void> _shareFile(String path) async {
    try {
      await const MethodChannel('com.auraplayer.share').invokeMethod('shareFile', {'path': path});
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sharing file: ${e.message}')),
        );
      }
    }
  }


  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadSongs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSongs() async {
    try {
      final songs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );
      
      setState(() {
        _allSongs = songs;
        _filteredSongs = songs;
      });
    } catch (e) {
      print("Error querying songs: $e");
    }
  }

  void _filterSongs(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredSongs = _allSongs;
      } else {
        _filteredSongs = _allSongs
            .where((song) =>
                song.title.toLowerCase().contains(query.toLowerCase()) ||
                song.artist!.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primary.withOpacity(0.12),
              Theme.of(context).colorScheme.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              _buildTabBar(),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Songs Tab
                    _filteredSongs.isEmpty ? _buildEmptyState() : _buildSongList(),
                    
                    // Playlists Tab
                    _buildPlaylistsTab(),
                    
                    // Folders Tab
                    _buildFoldersTab(),
                    
                    // Favorites Tab
                    _buildFavoritesTab(),
                  ],
                ),
              ),
              _buildMiniPlayer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (!_isSearching)
            const Text(
              'Aura Music',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            )
          else
            Expanded(
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search title or artist...',
                  hintStyle: const TextStyle(color: Color(0xFFA7A9BE)),
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.search, color: primaryColor),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white),
                    onPressed: () {
                      _filterSongs("");
                      setState(() {
                        _isSearching = false;
                      });
                    },
                  ),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 18),
                onChanged: _filterSongs,
              ),
            ),
          if (!_isSearching)
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.search, size: 28, color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _isSearching = true;
                    });
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.queue_music_rounded, size: 28, color: Colors.white),
                  tooltip: "Play Queue",
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const QueueScreen()),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.palette_rounded, size: 28, color: Colors.white),
                  tooltip: "Themes",
                  onPressed: () => _showThemeSelector(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _showThemeSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  "Select Theme",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const Divider(color: Colors.white10, height: 1),
              Flexible(
                child: StreamBuilder<AppTheme>(
                  stream: _playlistManager.themeStream,
                  builder: (context, snapshot) {
                    final activeTheme = snapshot.data ?? PlaylistManager.themes[0];
                    return GridView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(16),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 2.2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: PlaylistManager.themes.length,
                      itemBuilder: (context, index) {
                        final theme = PlaylistManager.themes[index];
                        final isSelected = theme.name == activeTheme.name;
                        return GestureDetector(
                          onTap: () {
                            _playlistManager.setTheme(index);
                          },
                          child: MetallicContainer(
                            theme: theme,
                            isHighlighted: isSelected,
                            borderRadius: 16,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                // Mini Palette Preview
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: theme.metallicColors.take(2).toList(),
                                    ),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    theme.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      fontSize: 13,
                                      color: isSelected ? theme.primary : Colors.white70,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabBar() {
    final activeTheme = _playlistManager.currentTheme;
    return MetallicContainer(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      height: 48,
      borderRadius: 16,
      theme: activeTheme,
      isHighlighted: true,
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: activeTheme.metallicColors.take(2).toList(),
            stops: const [0.0, 1.0],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: const Color(0xFFA7A9BE),
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        dividerColor: Colors.transparent,
        tabs: const [
          Tab(text: "Songs"),
          Tab(text: "Playlists"),
          Tab(text: "Folders"),
          Tab(text: "Favorites"),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _searchQuery.isEmpty ? Icons.music_off_rounded : Icons.search_off_rounded,
            size: 70,
            color: Colors.white24,
          ),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isEmpty ? 'No offline music found' : 'No matches found',
            style: const TextStyle(fontSize: 16, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _buildSongList() {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: _filteredSongs.length,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemBuilder: (context, index) {
        final song = _filteredSongs[index];
        return _buildSongTile(song, _filteredSongs, index);
      },
    );
  }

  Widget _buildSongTile(SongModel song, List<SongModel> playlistContext, int index) {
    return StreamBuilder<int>(
      stream: _audioHandler.currentIndexStream,
      builder: (context, snapshot) {
        final isPlayingThis = _audioHandler.currentSong?.id == song.id;
        final activeTheme = _playlistManager.currentTheme;
        return MetallicContainer(
          margin: const EdgeInsets.only(bottom: 10),
          theme: activeTheme,
          isHighlighted: isPlayingThis,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: QueryArtworkWidget(
                id: song.id,
                type: ArtworkType.AUDIO,
                nullArtworkWidget: Container(
                  width: 50,
                  height: 50,
                  color: const Color(0xFF2E2B38),
                  child: Icon(Icons.music_note, color: Theme.of(context).colorScheme.primary),
                ),
              ),
            ),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isPlayingThis ? Theme.of(context).colorScheme.primary : Colors.white,
              ),
            ),
            subtitle: Text(
              song.artist ?? "Unknown Artist",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: isPlayingThis 
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.7)
                    : const Color(0xFFA7A9BE),
              ),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white54),
              onPressed: () => _showSongMenu(song),
            ),
            onTap: () => _playAndOpenPlayer(playlistContext, index),
          ),
        );
      },
    );
  }

  void _showSongMenu(SongModel song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B29),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: QueryArtworkWidget(
                        id: song.id,
                        type: ArtworkType.AUDIO,
                        artworkWidth: 44,
                        artworkHeight: 44,
                        nullArtworkWidget: Container(
                          width: 44,
                          height: 44,
                          color: const Color(0xFF2E2B38),
                          child: Icon(Icons.music_note, color: Theme.of(context).colorScheme.primary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          Text(
                            song.artist ?? "Unknown Artist",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xFFA7A9BE), fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white10),
              ListTile(
                leading: StreamBuilder<List<int>>(
                  stream: _playlistManager.favoritesStream,
                  builder: (context, snapshot) {
                    final isFav = _playlistManager.isFavorite(song.id);
                    return Icon(
                      isFav ? Icons.favorite : Icons.favorite_border_rounded,
                      color: isFav ? Colors.redAccent : Colors.white70,
                    );
                  },
                ),
                title: const Text('Add / Remove from Favorites'),
                onTap: () {
                  _playlistManager.toggleFavorite(song.id);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.playlist_add, color: Theme.of(context).colorScheme.primary),
                title: const Text('Add to Playlist'),
                onTap: () {
                  Navigator.pop(context);
                  _showPlaylistPicker(song);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_rounded, color: Colors.lightBlueAccent),
                title: const Text('Share Song File'),
                onTap: () {
                  Navigator.pop(context);
                  _shareFile(song.data);
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  void _showPlaylistPicker(SongModel song) {
    showDialog(
      context: context,
      builder: (context) {
        return StreamBuilder<Map<String, List<int>>>(
          stream: _playlistManager.playlistsStream,
          builder: (context, snapshot) {
            final playlists = snapshot.data ?? {};
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1B29),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text('Add to Playlist', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      leading: Icon(Icons.add, color: Theme.of(context).colorScheme.primary),
                      title: Text('Create New Playlist', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
                      onTap: () {
                        Navigator.pop(context);
                        _showCreatePlaylistDialog(songIdToInsert: song.id);
                      },
                    ),
                    const Divider(color: Colors.white10),
                    if (playlists.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Text("No custom playlists yet", textAlign: TextAlign.center, style: TextStyle(color: Colors.white30)),
                      )
                    else
                      ...playlists.keys.map((name) {
                        return ListTile(
                          leading: const Icon(Icons.playlist_play, color: Colors.white54),
                          title: Text(name),
                          onTap: () {
                            _playlistManager.addSongToPlaylist(name, song.id);
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Added to "$name"')),
                            );
                          },
                        );
                      }).toList(),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCreatePlaylistDialog({int? songIdToInsert}) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1B29),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('New Playlist'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Enter playlist name...',
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),
            ),
          ),
          actions: [
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
              onPressed: () => Navigator.pop(context),
            ),
            TextButton(
              child: Text('Create', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
              onPressed: () async {
                final name = controller.text.trim();
                if (name.isNotEmpty) {
                  await _playlistManager.createPlaylist(name);
                  if (songIdToInsert != null) {
                    await _playlistManager.addSongToPlaylist(name, songIdToInsert);
                  }
                  if (mounted) {
                    Navigator.pop(context);
                    showMultiSongSelector(
                      context: context,
                      playlistName: name,
                      allSongs: _allSongs,
                      initialSelectedIds: songIdToInsert != null ? [songIdToInsert] : [],
                      playlistManager: _playlistManager,
                      onSaved: (_) {},
                    );
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(String playlistName) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1B29),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Delete Playlist', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Text('Are you sure you want to delete the playlist "$playlistName"?', style: const TextStyle(color: Color(0xFFA7A9BE))),
          actions: [
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
              onPressed: () => Navigator.pop(context),
            ),
            TextButton(
              child: const Text('Delete', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
              onPressed: () {
                _playlistManager.deletePlaylist(playlistName);
                Navigator.pop(context);
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlaylistsTab() {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return StreamBuilder<Map<String, List<int>>>(
      stream: _playlistManager.playlistsStream,
      builder: (context, snapshot) {
        final playlists = snapshot.data ?? {};
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: ElevatedButton.icon(
                onPressed: () => _showCreatePlaylistDialog(),
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text("New Playlist"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            Expanded(
              child: playlists.isEmpty
                  ? const Center(child: Text("No custom playlists yet", style: TextStyle(color: Colors.white30)))
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      itemCount: playlists.length,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemBuilder: (context, index) {
                        final name = playlists.keys.elementAt(index);
                        final trackIds = playlists[name]!;
                        final activeTheme = _playlistManager.currentTheme;
                        return MetallicContainer(
                          margin: const EdgeInsets.only(bottom: 10),
                          theme: activeTheme,
                          child: ListTile(
                            leading: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2E2B38),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.playlist_play, color: primaryColor),
                            ),
                            title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text("${trackIds.length} Songs", style: const TextStyle(color: Color(0xFFA7A9BE))),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(
                                    backgroundColor: primaryColor.withOpacity(0.12),
                                    foregroundColor: primaryColor,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    showMultiSongSelector(
                                      context: context,
                                      playlistName: name,
                                      allSongs: _allSongs,
                                      initialSelectedIds: trackIds,
                                      playlistManager: _playlistManager,
                                      onSaved: (_) {},
                                    );
                                  },
                                  child: const Text("Edit", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                                  tooltip: "Delete Playlist",
                                  onPressed: () => _showDeleteConfirmDialog(name),
                                ),
                              ],
                            ),
                            onTap: () => _openPlaylistTracksScreen(name, trackIds),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  void _openPlaylistTracksScreen(String playlistName, List<int> trackIds) {
    final playlistSongs = _allSongs.where((song) => trackIds.contains(song.id)).toList();
    Navigator.of(context).push(
      createPremiumRoute(
        PlaylistDetailScreen(
          title: playlistName,
          songs: playlistSongs,
          allSongs: _allSongs,
        ),
      ),
    );
  }

  Widget _buildFavoritesTab() {
    return StreamBuilder<List<int>>(
      stream: _playlistManager.favoritesStream,
      builder: (context, snapshot) {
        final favIds = snapshot.data ?? [];
        final favSongs = _allSongs.where((song) => favIds.contains(song.id)).toList();

        if (favSongs.isEmpty) {
          return const Center(child: Text("No favorited songs yet", style: TextStyle(color: Colors.white30)));
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: favSongs.length,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemBuilder: (context, index) {
            final song = favSongs[index];
            return _buildSongTile(song, favSongs, index);
          },
        );
      },
    );
  }

  void _playAndOpenPlayer(List<SongModel> playlist, int index) {
    final song = playlist[index];
    final isCurrent = _audioHandler.currentSong?.id == song.id;
    if (!isCurrent) {
      _audioHandler.setPlaylist(playlist, index);
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const PlayerScreen(),
        transitionDuration: const Duration(milliseconds: 500),
        reverseTransitionDuration: const Duration(milliseconds: 500),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          final curve = CurvedAnimation(
            parent: animation,
            curve: Curves.fastOutSlowIn,
            reverseCurve: Curves.fastOutSlowIn.flipped,
          );
          return SlideTransition(
            position: Tween<Offset>(begin: begin, end: end).animate(curve),
            child: child,
          );
        },
      ),
    );
  }

  Widget _buildMiniPlayer() {
    return StreamBuilder<int>(
      stream: _audioHandler.currentIndexStream,
      builder: (context, indexSnapshot) {
        final currentSong = _audioHandler.currentSong;
        if (currentSong == null) return const SizedBox.shrink();
        final activeTheme = _playlistManager.currentTheme;

        return GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) => const PlayerScreen(),
                transitionDuration: const Duration(milliseconds: 500),
                reverseTransitionDuration: const Duration(milliseconds: 500),
                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                  const begin = Offset(0.0, 1.0);
                  const end = Offset.zero;
                  final curve = CurvedAnimation(
                    parent: animation,
                    curve: Curves.fastOutSlowIn,
                    reverseCurve: Curves.fastOutSlowIn.flipped,
                  );
                  return SlideTransition(
                    position: Tween<Offset>(begin: begin, end: end).animate(curve),
                    child: child,
                  );
                },
              ),
            );
          },
          child: MetallicContainer(
            margin: const EdgeInsets.all(16),
            height: 70,
            theme: activeTheme,
            isHighlighted: true,
            borderRadius: 20,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      // Hero Widget added for smooth album art morphing transition
                      Hero(
                        tag: 'album_art_${currentSong.id}',
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: QueryArtworkWidget(
                            id: currentSong.id,
                            type: ArtworkType.AUDIO,
                            artworkWidth: 44,
                            artworkHeight: 44,
                            nullArtworkWidget: Container(
                              width: 44,
                              height: 44,
                              color: const Color(0xFF2E2B38),
                              child: Icon(Icons.music_note, size: 20, color: Theme.of(context).colorScheme.primary),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentSong.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Text(
                              currentSong.artist ?? "Unknown Artist",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFFA7A9BE), fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      StreamBuilder<PlayerState>(
                        stream: _audioHandler.player.playerStateStream,
                        builder: (context, stateSnapshot) {
                          final playing = stateSnapshot.data?.playing ?? false;
                          return IconButton(
                            icon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              transitionBuilder: (child, animation) {
                                return ScaleTransition(scale: animation, child: child);
                              },
                              child: Icon(
                                playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
                                key: ValueKey<bool>(playing),
                                size: 40,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            onPressed: () {
                              if (playing) {
                                _audioHandler.pause();
                              } else {
                                _audioHandler.play();
                              }
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Sub-screen for showing custom playlist or favorite tracks list.
class PlaylistDetailScreen extends StatefulWidget {
  final String title;
  final List<SongModel> songs;
  final List<SongModel> allSongs;

  const PlaylistDetailScreen({
    super.key,
    required this.title,
    required this.songs,
    required this.allSongs,
  });

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  final AudioHandler _audioHandler = AudioHandler();
  final PlaylistManager _playlistManager = PlaylistManager();
  late List<SongModel> _currentSongs;

  Future<void> _shareFile(String path) async {
    try {
      await const MethodChannel('com.auraplayer.share').invokeMethod('shareFile', {'path': path});
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sharing file: ${e.message}')),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _currentSongs = List.from(widget.songs);
  }

  Future<void> _reorderSongs(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    setState(() {
      final song = _currentSongs.removeAt(oldIndex);
      _currentSongs.insert(newIndex, song);
    });
    await _playlistManager.reorderPlaylistSongs(widget.title, oldIndex, newIndex);
  }

  void _showMultiSongSelector(BuildContext context) {
    final currentIds = _currentSongs.map((s) => s.id).toList();
    showMultiSongSelector(
      context: context,
      playlistName: widget.title,
      allSongs: widget.allSongs,
      initialSelectedIds: currentIds,
      playlistManager: _playlistManager,
      onSaved: (updatedSongs) {
        setState(() {
          _currentSongs = updatedSongs;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF1E1B29),
        elevation: 0,
        actions: [
          // Plus-check icon to add multiple songs
          IconButton(
            icon: Icon(Icons.playlist_add_check_rounded, size: 28, color: Theme.of(context).colorScheme.primary),
            tooltip: "Add/Remove Multiple Songs",
            onPressed: () => _showMultiSongSelector(context),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E1B29), Color(0xFF0F0E17)],
          ),
        ),
        child: _currentSongs.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("This playlist has no songs", style: TextStyle(color: Colors.white30)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white),
                      onPressed: () => _showMultiSongSelector(context),
                      child: const Text("Add Songs Now"),
                    ),
                  ],
                ),
              )
            : ReorderableListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: _currentSongs.length,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                buildDefaultDragHandles: false,
                onReorder: _reorderSongs,
                itemBuilder: (context, index) {
                  final song = _currentSongs[index];
                  return StreamBuilder<int>(
                    key: ValueKey('playlist_${song.id}_$index'),
                    stream: _audioHandler.currentIndexStream,
                    builder: (context, snapshot) {
                      final isPlayingThis = _audioHandler.currentSong?.id == song.id;
                      final activeTheme = _playlistManager.currentTheme;
                      return MetallicContainer(
                        margin: const EdgeInsets.only(bottom: 10),
                        theme: activeTheme,
                        isHighlighted: isPlayingThis,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: QueryArtworkWidget(
                              id: song.id,
                              type: ArtworkType.AUDIO,
                              nullArtworkWidget: Container(
                                width: 50,
                                height: 50,
                                color: const Color(0xFF2E2B38),
                                child: Icon(Icons.music_note, color: Theme.of(context).colorScheme.primary),
                              ),
                            ),
                          ),
                          title: Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: isPlayingThis ? Theme.of(context).colorScheme.primary : Colors.white,
                            ),
                          ),
                          subtitle: Text(
                            song.artist ?? "Unknown Artist",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isPlayingThis 
                                  ? Theme.of(context).colorScheme.primary.withOpacity(0.7)
                                  : const Color(0xFFA7A9BE),
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, color: Colors.white54, size: 20),
                                onPressed: () async {
                                  await _playlistManager.removeSongFromPlaylist(widget.title, song.id);
                                  setState(() {
                                    _currentSongs.removeAt(index);
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Removed from "${widget.title}"')),
                                  );
                                },
                              ),
                              ReorderableDragStartListener(
                                index: index,
                                child: const Icon(Icons.drag_handle_rounded, color: Colors.white30, size: 22),
                              ),
                            ],
                          ),
                          onTap: () {
                            final isCurrent = _audioHandler.currentSong?.id == song.id;
                            if (!isCurrent) {
                              _audioHandler.setPlaylist(_currentSongs, index);
                            }
                            Navigator.of(context).push(
                              PageRouteBuilder(
                                pageBuilder: (context, animation, secondaryAnimation) => const PlayerScreen(),
                                transitionDuration: const Duration(milliseconds: 500),
                                reverseTransitionDuration: const Duration(milliseconds: 500),
                                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                  const begin = Offset(0.0, 1.0);
                                  const end = Offset.zero;
                                  final curve = CurvedAnimation(
                                    parent: animation,
                                    curve: Curves.fastOutSlowIn,
                                    reverseCurve: Curves.fastOutSlowIn.flipped,
                                  );
                                  return SlideTransition(
                                    position: Tween<Offset>(begin: begin, end: end).animate(curve),
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}

// Premium Page transition creator
Route createPremiumRoute(Widget page) {
  return PageRouteBuilder(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 350),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      const begin = Offset(0.08, 0.0);
      const end = Offset.zero;
      const curve = Curves.easeInOutCubic;
      var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
      
      return SlideTransition(
        position: animation.drive(tween),
        child: FadeTransition(
          opacity: animation,
          child: child,
        ),
      );
    },
  );
}

// Global batch song selector dialog helper
void showMultiSongSelector({
  required BuildContext context,
  required String playlistName,
  required List<SongModel> allSongs,
  required List<int> initialSelectedIds,
  required PlaylistManager playlistManager,
  required Function(List<SongModel> updatedSongs) onSaved,
}) {
  showDialog(
    context: context,
    builder: (context) {
      List<int> tempSelectedIds = List.from(initialSelectedIds);
      String searchQuery = "";
      final searchController = TextEditingController();

      return StatefulBuilder(
        builder: (context, setDialogState) {
          final filteredSongs = allSongs.where((song) {
            if (searchQuery.isEmpty) return true;
            final query = searchQuery.toLowerCase();
            final matchesTitle = song.title.toLowerCase().contains(query);
            final matchesArtist = (song.artist ?? "Unknown Artist").toLowerCase().contains(query);
            return matchesTitle || matchesArtist;
          }).toList();

          return AlertDialog(
            backgroundColor: const Color(0xFF1E1B29),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Manage "$playlistName"',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(
                children: [
                  // Search Bar
                  MetallicContainer(
                    height: 40,
                    borderRadius: 12,
                    theme: playlistManager.currentTheme,
                    isHighlighted: true,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: searchController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: "Search songs...",
                        hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                        prefixIcon: Icon(Icons.search, size: 18, color: Theme.of(context).colorScheme.primary),
                        suffixIcon: searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16, color: Colors.white54),
                                onPressed: () {
                                  searchController.clear();
                                  setDialogState(() {
                                    searchQuery = "";
                                  });
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          searchQuery = val;
                        });
                      },
                    ),
                  ),
                  // Select All / Deselect All Row
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "${tempSelectedIds.length} selected",
                          style: const TextStyle(color: Color(0xFFA7A9BE), fontSize: 12),
                        ),
                        Row(
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  for (final s in filteredSongs) {
                                    if (!tempSelectedIds.contains(s.id)) {
                                      tempSelectedIds.add(s.id);
                                    }
                                  }
                                });
                              },
                              child: Text("Select All", style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  for (final s in filteredSongs) {
                                    tempSelectedIds.remove(s.id);
                                  }
                                });
                              },
                              child: const Text("Clear All", style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 8),
                  // Songs List
                  Expanded(
                    child: filteredSongs.isEmpty
                        ? const Center(
                            child: Text(
                              "No songs found",
                              style: TextStyle(color: Colors.white24, fontSize: 14),
                            ),
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: filteredSongs.length,
                            itemBuilder: (context, index) {
                              final song = filteredSongs[index];
                              final isChecked = tempSelectedIds.contains(song.id);
                              return Theme(
                                data: ThemeData(
                                  unselectedWidgetColor: Colors.white30,
                                ),
                                child: CheckboxListTile(
                                  activeColor: Theme.of(context).colorScheme.primary,
                                  checkColor: Colors.white,
                                  value: isChecked,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    song.title.trim().isEmpty ? song.displayNameWOExt : song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                  ),
                                  subtitle: Text(
                                    "${song.artist ?? "Unknown Artist"} • ${song.displayName}",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: Color(0xFFA7A9BE)),
                                  ),
                                  onChanged: (bool? checked) {
                                    setDialogState(() {
                                      if (checked == true) {
                                        tempSelectedIds.add(song.id);
                                      } else {
                                        tempSelectedIds.remove(song.id);
                                      }
                                    });
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                onPressed: () => Navigator.pop(context),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () async {
                  for (final song in allSongs) {
                    final shouldBeInPlaylist = tempSelectedIds.contains(song.id);
                    final currentlyInPlaylist = initialSelectedIds.contains(song.id);

                    if (shouldBeInPlaylist && !currentlyInPlaylist) {
                      await playlistManager.addSongToPlaylist(playlistName, song.id);
                    } else if (!shouldBeInPlaylist && currentlyInPlaylist) {
                      await playlistManager.removeSongFromPlaylist(playlistName, song.id);
                    }
                  }

                  final updatedSongs = allSongs.where((s) => tempSelectedIds.contains(s.id)).toList();
                  onSaved(updatedSongs);

                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Playlist "$playlistName" updated successfully!'),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                },
              ),
            ],
          );
        },
      );
    },
  );
}

// Folder Browser Helpers
String getParentFolderPath(String filePath) {
  int lastSlash = filePath.lastIndexOf('/');
  int lastBackslash = filePath.lastIndexOf('\\');
  int index = lastSlash > lastBackslash ? lastSlash : lastBackslash;
  if (index == -1) return "Root";
  return filePath.substring(0, index);
}

String getFolderName(String folderPath) {
  int lastSlash = folderPath.lastIndexOf('/');
  int lastBackslash = folderPath.lastIndexOf('\\');
  int index = lastSlash > lastBackslash ? lastSlash : lastBackslash;
  if (index == -1) return folderPath;
  return folderPath.substring(index + 1);
}

extension FolderBrowserExtension on _LibraryScreenState {
  Map<String, List<SongModel>> _getFoldersMap() {
    final Map<String, List<SongModel>> foldersMap = {};
    for (final song in _allSongs) {
      final folderPath = getParentFolderPath(song.data);
      if (!foldersMap.containsKey(folderPath)) {
        foldersMap[folderPath] = [];
      }
      foldersMap[folderPath]!.add(song);
    }
    return foldersMap;
  }

  Widget _buildFoldersTab() {
    final foldersMap = _getFoldersMap();
    if (foldersMap.isEmpty) {
      return const Center(child: Text("No folders containing music found", style: TextStyle(color: Colors.white30)));
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: foldersMap.length,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemBuilder: (context, index) {
        final path = foldersMap.keys.elementAt(index);
        final folderSongs = foldersMap[path]!;
        final folderName = getFolderName(path);

        final activeTheme = _playlistManager.currentTheme;
        return MetallicContainer(
          margin: const EdgeInsets.only(bottom: 10),
          theme: activeTheme,
          child: ListTile(
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: const Color(0xFF2E2B38),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.folder_rounded, color: Theme.of(context).colorScheme.primary),
            ),
            title: Text(folderName, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              "${folderSongs.length} Songs • $path",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFA7A9BE), fontSize: 12),
            ),
            onTap: () {
              Navigator.of(context).push(
                createPremiumRoute(
                  FolderDetailScreen(
                    folderName: folderName,
                    folderPath: path,
                    songs: folderSongs,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// Sub-screen for showing custom folder tracks list.
class FolderDetailScreen extends StatelessWidget {
  final String folderName;
  final String folderPath;
  final List<SongModel> songs;

  const FolderDetailScreen({
    super.key,
    required this.folderName,
    required this.folderPath,
    required this.songs,
  });

  @override
  Widget build(BuildContext context) {
    final AudioHandler audioHandler = AudioHandler();

    return Scaffold(
      appBar: AppBar(
        title: Text(folderName, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF1E1B29),
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.play_circle_fill_rounded, size: 28, color: Theme.of(context).colorScheme.primary),
            tooltip: "Play Folder",
            onPressed: () {
              if (songs.isNotEmpty) {
                audioHandler.setPlaylist(songs, 0);
              }
            },
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E1B29), Color(0xFF0F0E17)],
          ),
        ),
        child: ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: songs.length,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemBuilder: (context, index) {
            final song = songs[index];
            return StreamBuilder<int>(
              stream: audioHandler.currentIndexStream,
              builder: (context, snapshot) {
                final isPlayingThis = audioHandler.currentSong?.id == song.id;
                final activeTheme = PlaylistManager().currentTheme;
                return MetallicContainer(
                  margin: const EdgeInsets.only(bottom: 10),
                  theme: activeTheme,
                  isHighlighted: isPlayingThis,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: QueryArtworkWidget(
                        id: song.id,
                        type: ArtworkType.AUDIO,
                        nullArtworkWidget: Container(
                          width: 50,
                          height: 50,
                          color: const Color(0xFF2E2B38),
                          child: Icon(Icons.music_note, color: Theme.of(context).colorScheme.primary),
                        ),
                      ),
                    ),
                    title: Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isPlayingThis ? Theme.of(context).colorScheme.primary : Colors.white,
                      ),
                    ),
                    subtitle: Text(
                      song.artist ?? "Unknown Artist",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isPlayingThis 
                            ? Theme.of(context).colorScheme.primary.withOpacity(0.7)
                            : const Color(0xFFA7A9BE),
                      ),
                    ),
                    onTap: () {
                      final isCurrent = audioHandler.currentSong?.id == song.id;
                      if (!isCurrent) {
                        audioHandler.setPlaylist(songs, index);
                      }
                      Navigator.of(context).push(
                        PageRouteBuilder(
                          pageBuilder: (context, animation, secondaryAnimation) => const PlayerScreen(),
                          transitionDuration: const Duration(milliseconds: 500),
                          reverseTransitionDuration: const Duration(milliseconds: 500),
                          transitionsBuilder: (context, animation, secondaryAnimation, child) {
                            const begin = Offset(0.0, 1.0);
                            const end = Offset.zero;
                            final curve = CurvedAnimation(
                              parent: animation,
                              curve: Curves.fastOutSlowIn,
                              reverseCurve: Curves.fastOutSlowIn.flipped,
                            );
                            return SlideTransition(
                              position: Tween<Offset>(begin: begin, end: end).animate(curve),
                              child: child,
                            );
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
