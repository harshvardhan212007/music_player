import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'audio_handler.dart';
import 'playlist_manager.dart';

class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key});

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  final AudioHandler _audioHandler = AudioHandler();
  final OnAudioQuery _audioQuery = OnAudioQuery();

  Color get _primaryColor => Theme.of(context).colorScheme.primary;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Background Gradient dynamically matching the active theme primary color
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _primaryColor.withOpacity(0.15),
                  Theme.of(context).colorScheme.background,
                ],
              ),
            ),
          ),
          
          // Blur background
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(color: Colors.black.withOpacity(0.4)),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 16),
                  Expanded(
                    flex: 3,
                    child: _buildQueueList(),
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  Expanded(
                    flex: 2,
                    child: _buildRecommendationsList(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 24, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const Text(
            'PLAY QUEUE',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              color: Color(0xFFA7A9BE),
            ),
          ),
          const SizedBox(width: 48), // To balance the back button
        ],
      ),
    );
  }

  Widget _buildQueueList() {
    return StreamBuilder<List<SongModel>>(
      stream: _audioHandler.queueStream,
      builder: (context, queueSnapshot) {
        final queue = queueSnapshot.data ?? [];
        if (queue.isEmpty) {
          return const Center(
            child: Text(
              "Play queue is empty",
              style: TextStyle(fontSize: 16, color: Colors.white30),
            ),
          );
        }

        return StreamBuilder<int>(
          stream: _audioHandler.currentIndexStream,
          builder: (context, indexSnapshot) {
            final currentIndex = indexSnapshot.data ?? -1;

            return ReorderableListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: queue.length,
              header: const Padding(
                padding: EdgeInsets.only(bottom: 12.0, left: 4.0),
                child: Text(
                  "Drag items to reorder the playlist",
                  style: TextStyle(color: Color(0xFFA7A9BE), fontSize: 13),
                ),
              ),
              onReorder: (oldIndex, newIndex) {
                _audioHandler.moveQueueItem(oldIndex, newIndex);
              },
              itemBuilder: (context, index) {
                final song = queue[index];
                final isCurrent = index == currentIndex;

                return Dismissible(
                  key: ValueKey(song.id.toString() + index.toString()),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
                  ),
                  onDismissed: (direction) {
                    _audioHandler.removeQueueItem(index);
                  },
                  child: MetallicContainer(
                    key: ValueKey('tile_${song.id}_$index'),
                    margin: const EdgeInsets.only(bottom: 8),
                    theme: PlaylistManager().currentTheme,
                    isHighlighted: isCurrent,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: QueryArtworkWidget(
                          id: song.id,
                          type: ArtworkType.AUDIO,
                          artworkWidth: 40,
                          artworkHeight: 40,
                          nullArtworkWidget: Container(
                            width: 40,
                            height: 40,
                            color: const Color(0xFF2E2B38),
                            child: Icon(Icons.music_note, size: 18, color: _primaryColor),
                          ),
                        ),
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isCurrent ? _primaryColor : Colors.white,
                        ),
                      ),
                      subtitle: Text(
                        song.artist ?? "Unknown Artist",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: isCurrent 
                              ? _primaryColor.withOpacity(0.7)
                              : const Color(0xFFA7A9BE),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isCurrent)
                            Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: Icon(Icons.volume_up_rounded, size: 18, color: _primaryColor),
                            ),
                          ReorderableDragStartListener(
                            index: index,
                            child: const Icon(Icons.drag_handle_rounded, color: Colors.white30, size: 24),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildRecommendationsList() {
    final currentSong = _audioHandler.currentSong;
    if (currentSong == null) return const SizedBox.shrink();

    return FutureBuilder<List<SongModel>>(
      future: _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      ),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: _primaryColor));
        }

        final allSongs = snapshot.data ?? [];
        final queue = _audioHandler.queue;

        // Exclude currently playing song
        final availableSongs = allSongs.where((song) => song.id != currentSong.id).toList();
        // Prefer songs not in queue
        final notInQueueSongs = availableSongs.where((song) => !queue.any((q) => q.id == song.id)).toList();

        final recommendations = <SongModel>[];
        // 1. Matches from songs not in queue by same artist
        recommendations.addAll(notInQueueSongs.where((song) => song.artist == currentSong.artist));

        // 2. Fallback to other songs not in queue
        if (recommendations.length < 5) {
          final extra = notInQueueSongs.where((song) => !recommendations.any((r) => r.id == song.id)).toList();
          extra.shuffle();
          final needed = 5 - recommendations.length;
          recommendations.addAll(extra.take(needed > extra.length ? extra.length : needed));
        }

        // 3. If list is still small, allow songs that are in the queue (excluding currently playing)
        if (recommendations.length < 5) {
          final remaining = availableSongs.where((song) => !recommendations.any((r) => r.id == song.id)).toList();
          remaining.shuffle();
          final needed = 5 - recommendations.length;
          recommendations.addAll(remaining.take(needed > remaining.length ? remaining.length : needed));
        }

        if (recommendations.isEmpty) {
          return const Center(child: Text("No recommendations found", style: TextStyle(color: Colors.white30, fontSize: 13)));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4.0, bottom: 8.0, top: 8.0),
              child: Text(
                "Recommended Next",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _primaryColor),
              ),
            ),
            Expanded(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: recommendations.length > 5 ? 5 : recommendations.length,
                itemBuilder: (context, index) {
                  final song = recommendations[index];
                  final activeTheme = PlaylistManager().currentTheme;
                  return MetallicContainer(
                    margin: const EdgeInsets.only(bottom: 8),
                    theme: activeTheme,
                    borderRadius: 12,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: QueryArtworkWidget(
                          id: song.id,
                          type: ArtworkType.AUDIO,
                          artworkWidth: 32,
                          artworkHeight: 32,
                          nullArtworkWidget: Container(
                            width: 32,
                            height: 32,
                            color: const Color(0xFF2E2B38),
                            child: Icon(Icons.music_note, size: 14, color: _primaryColor),
                          ),
                        ),
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        song.artist ?? "Unknown Artist",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Color(0xFFA7A9BE)),
                      ),
                      trailing: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _primaryColor,
                          side: BorderSide(color: _primaryColor.withOpacity(0.5)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          await _audioHandler.addSongToQueue(song);
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Added "${song.title}" to queue'),
                              duration: const Duration(seconds: 1),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          );
                        },
                        child: const Text("Add", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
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
}
