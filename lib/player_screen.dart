import 'dart:ui';
import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'audio_handler.dart';
import 'playlist_manager.dart';
import 'equalizer_screen.dart';
import 'queue_screen.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with SingleTickerProviderStateMixin {
  final AudioHandler _audioHandler = AudioHandler();
  final PlaylistManager _playlistManager = PlaylistManager();
  late AnimationController _rotationController;
  bool _showLyrics = false;
  bool _audiobookMode = false;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      duration: const Duration(seconds: 15),
      vsync: this,
    );

    // Sync rotation animation with audio playback state
    _audioHandler.player.playerStateStream.listen((state) {
      if (state.playing) {
        _rotationController.repeat();
      } else {
        _rotationController.stop();
      }
    });
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  void _showInfoDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B29),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(content, style: const TextStyle(color: Color(0xFFA7A9BE), height: 1.4, fontSize: 14)),
        actions: [
          TextButton(
            child: Text("Got it", style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<int>(
        stream: _audioHandler.currentIndexStream,
        builder: (context, snapshot) {
          final currentSong = _audioHandler.currentSong;
          if (currentSong == null) {
            return const Scaffold(
              body: Center(child: Text("No track loaded")),
            );
          }

          return Stack(
            children: [
              // Dynamic Background Gradient
              _buildBackgroundGradient(currentSong),
              
              // Blurring Glass effect
              BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: Container(
                  color: Colors.black.withOpacity(0.4),
                ),
              ),

              // Player Content
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    children: [
                      _buildAppBar(context),
                      const Spacer(),
                      _buildMiddleArea(currentSong),
                      const Spacer(),
                      _buildTrackInfo(currentSong),
                      const SizedBox(height: 24),
                      _buildProgressBar(),
                      const SizedBox(height: 24),
                      _buildPlayerControls(),
                      const Spacer(),
                      _buildVolumeControl(),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBackgroundGradient(SongModel song) {
    return AnimatedGradientBackground(
      title: song.title,
      artist: song.artist ?? "Unknown Artist",
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 36, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const Text(
            'NOW PLAYING',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              color: Color(0xFFA7A9BE),
            ),
          ),
          StreamBuilder<Duration?>(
            stream: _audioHandler.sleepTimeRemainingStream,
            builder: (context, snapshot) {
              final hasTimer = snapshot.data != null;
              return IconButton(
                icon: Icon(
                  Icons.snooze_rounded,
                  size: 26,
                  color: hasTimer ? Theme.of(context).colorScheme.primary : Colors.white,
                ),
                tooltip: "Sleep Timer",
                onPressed: () => _showSleepTimerMenu(context),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSpinningArt(SongModel song) {
    final activeTheme = _playlistManager.currentTheme;
    return Center(
      child: MetallicContainer(
        width: 260,
        height: 260,
        borderRadius: 130,
        shape: BoxShape.circle,
        borderWidth: 6.0,
        theme: activeTheme,
        isHighlighted: true,
        child: Hero(
          tag: 'album_art_${song.id}',
          child: RotationTransition(
            turns: _rotationController,
            child: ClipOval(
              child: QueryArtworkWidget(
                id: song.id,
                type: ArtworkType.AUDIO,
                artworkWidth: 248,
                artworkHeight: 248,
                nullArtworkWidget: Container(
                  color: const Color(0xFF1E1B29),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.album_rounded,
                        size: 200,
                        color: Colors.white10,
                      ),
                      Icon(
                        Icons.music_note_rounded,
                        size: 70,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrackInfo(SongModel song) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      _showLyrics ? Icons.image_rounded : Icons.lyrics_rounded,
                      color: _showLyrics ? Theme.of(context).colorScheme.primary : Colors.white70,
                      size: 26,
                    ),
                    tooltip: _showLyrics ? "Show Album Art" : "Show Lyrics",
                    onPressed: () {
                      setState(() {
                        _showLyrics = !_showLyrics;
                      });
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.menu_book_rounded,
                      size: 26,
                      color: _audiobookMode ? Theme.of(context).colorScheme.primary : Colors.white70,
                    ),
                    tooltip: "Audiobook Mode",
                    onPressed: () {
                      setState(() {
                        _audiobookMode = !_audiobookMode;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(_audiobookMode ? "Audiobook Mode Active (+/-15s skip, Speed control)" : "Standard Music Mode Active"),
                          duration: const Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      );
                    },
                  ),
                ],
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      song.artist ?? "Unknown Artist",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFFA7A9BE),
                      ),
                    ),
                  ],
                ),
              ),
              StreamBuilder<List<int>>(
                stream: _playlistManager.favoritesStream,
                builder: (context, snapshot) {
                  final isFav = _playlistManager.isFavorite(song.id);
                  return IconButton(
                    icon: Icon(
                      isFav ? Icons.favorite : Icons.favorite_border_rounded,
                      color: isFav ? Colors.redAccent : Colors.white70,
                      size: 28,
                    ),
                    onPressed: () {
                      _playlistManager.toggleFavorite(song.id);
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar() {
    return StreamBuilder<PositionData>(
      stream: _audioHandler.positionDataStream,
      builder: (context, snapshot) {
        final positionData = snapshot.data ?? PositionData(Duration.zero, Duration.zero, Duration.zero);
        return ProgressBar(
          progress: positionData.position,
          buffered: positionData.bufferedPosition,
          total: positionData.duration,
          progressBarColor: Theme.of(context).colorScheme.primary,
          baseBarColor: Colors.white12,
          bufferedBarColor: Colors.white24,
          thumbColor: Theme.of(context).colorScheme.primary,
          timeLabelTextStyle: const TextStyle(color: Color(0xFFA7A9BE), fontSize: 12),
          onSeek: _audioHandler.seek,
        );
      },
    );
  }

  Widget _buildPlayerControls() {
    final activeTheme = _playlistManager.currentTheme;
    if (_audiobookMode) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Speed Control
          StreamBuilder<double>(
            stream: _audioHandler.player.speedStream,
            builder: (context, snapshot) {
              final speed = snapshot.data ?? 1.0;
              return MetallicContainer(
                height: 40,
                borderRadius: 12,
                theme: activeTheme,
                isHighlighted: true,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton.icon(
                  icon: Icon(Icons.speed_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
                  label: Text(
                    "${speed}x",
                    style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  onPressed: () => _showSpeedMenu(context),
                ),
              );
            },
          ),
 
          // Skip Back 15s
          MetallicContainer(
            width: 54,
            height: 54,
            borderRadius: 27,
            shape: BoxShape.circle,
            theme: activeTheme,
            child: IconButton(
              icon: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.rotate_left_rounded, color: Colors.white, size: 28),
                  Positioned(
                    top: 10,
                    child: const Text(
                      "15",
                      style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              tooltip: "Skip Back 15s",
              onPressed: _audioHandler.skipBackward15,
            ),
          ),
 
          // Play / Pause
          StreamBuilder<PlayerState>(
            stream: _audioHandler.player.playerStateStream,
            builder: (context, snapshot) {
              final playing = snapshot.data?.playing ?? false;
              return MetallicContainer(
                height: 76,
                width: 76,
                borderRadius: 38,
                shape: BoxShape.circle,
                borderWidth: 2.0,
                theme: activeTheme,
                isHighlighted: true,
                child: IconButton(
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, animation) {
                      return ScaleTransition(scale: animation, child: child);
                    },
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      key: ValueKey<bool>(playing),
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                  onPressed: () {
                    if (playing) {
                      _audioHandler.pause();
                    } else {
                      _audioHandler.play();
                    }
                  },
                ),
              );
            },
          ),
 
          // Skip Forward 15s
          MetallicContainer(
            width: 54,
            height: 54,
            borderRadius: 27,
            shape: BoxShape.circle,
            theme: activeTheme,
            child: IconButton(
              icon: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.rotate_right_rounded, color: Colors.white, size: 28),
                  Positioned(
                    top: 10,
                    child: const Text(
                      "15",
                      style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              tooltip: "Skip Forward 15s",
              onPressed: _audioHandler.skipForward15,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Shuffle Control + Info Button
        StreamBuilder<bool>(
          stream: _audioHandler.player.shuffleModeEnabledStream,
          builder: (context, snapshot) {
            final shuffle = snapshot.data ?? false;
            return _buildOverlayedIconButton(
              icon: Icons.shuffle_rounded,
              color: shuffle ? Theme.of(context).colorScheme.primary : Colors.white54,
              size: 26,
              onPressed: _audioHandler.toggleSmartShuffle,
              onInfoPressed: () => _showInfoDialog(
                context,
                "Smart Shuffle",
                "When enabled, the shuffler randomizes your playlist but automatically spaces out songs from the same artist to keep the mix fresh."
              ),
            );
          },
        ),
 
        // Skip Previous
        MetallicContainer(
          width: 54,
          height: 54,
          borderRadius: 27,
          shape: BoxShape.circle,
          theme: activeTheme,
          child: IconButton(
            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 28),
            onPressed: _audioHandler.skipToPrevious,
          ),
        ),
 
        // Play / Pause
        StreamBuilder<PlayerState>(
          stream: _audioHandler.player.playerStateStream,
          builder: (context, snapshot) {
            final playing = snapshot.data?.playing ?? false;
            return MetallicContainer(
              height: 76,
              width: 76,
              borderRadius: 38,
              shape: BoxShape.circle,
              borderWidth: 2.0,
              theme: activeTheme,
              isHighlighted: true,
              child: IconButton(
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, animation) {
                    return ScaleTransition(scale: animation, child: child);
                  },
                  child: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    key: ValueKey<bool>(playing),
                    color: Colors.white,
                    size: 40,
                  ),
                ),
                onPressed: () {
                  if (playing) {
                    _audioHandler.pause();
                  } else {
                    _audioHandler.play();
                  }
                },
              ),
            );
          },
        ),
 
        // Skip Next
        MetallicContainer(
          width: 54,
          height: 54,
          borderRadius: 27,
          shape: BoxShape.circle,
          theme: activeTheme,
          child: IconButton(
            icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 28),
            onPressed: _audioHandler.skipToNext,
          ),
        ),
 
        // Repeat Control + Info Button
        StreamBuilder<LoopMode>(
          stream: _audioHandler.player.loopModeStream,
          builder: (context, snapshot) {
            final loopMode = snapshot.data ?? LoopMode.off;
            IconData icon = Icons.repeat_rounded;
            Color color = Colors.white54;
            if (loopMode == LoopMode.all) {
              color = Theme.of(context).colorScheme.primary;
            } else if (loopMode == LoopMode.one) {
              icon = Icons.repeat_one_rounded;
              color = Theme.of(context).colorScheme.primary;
            }
            return _buildOverlayedIconButton(
              icon: icon,
              color: color,
              size: 26,
              onPressed: _audioHandler.toggleRepeat,
              onInfoPressed: () => _showInfoDialog(
                context,
                "Repeat Mode",
                "Toggles between three loop behaviors:\n\n• Off (Grey): Playback stops when the queue ends.\n• Repeat All (Orange): Loops your entire queue endlessly.\n• Repeat One (Orange with '1'): Continually loops only the current track."
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildVolumeControl() {
    final activeTheme = _playlistManager.currentTheme;
    return MetallicContainer(
      theme: activeTheme,
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.equalizer_rounded, size: 24, color: Colors.white70),
            tooltip: "Equalizer",
            onPressed: () {
              Navigator.of(context).push(
                _createPremiumRoute(const EqualizerScreen()),
              );
            },
          ),
          const Icon(Icons.volume_mute_rounded, size: 18, color: Colors.white54),
          Expanded(
            child: StreamBuilder<double>(
              stream: _audioHandler.player.volumeStream,
              builder: (context, snapshot) {
                final volume = snapshot.data ?? 1.0;
                return Slider(
                  value: volume,
                  activeColor: Theme.of(context).colorScheme.primary,
                  inactiveColor: Colors.white12,
                  onChanged: _audioHandler.player.setVolume,
                );
              },
            ),
          ),
          const Icon(Icons.volume_up_rounded, size: 18, color: Colors.white54),
          IconButton(
            icon: const Icon(Icons.queue_music_rounded, size: 24, color: Colors.white70),
            tooltip: "Play Queue",
            onPressed: () {
              Navigator.of(context).push(
                _createPremiumRoute(const QueueScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayedIconButton({
    required IconData icon,
    required Color color,
    required double size,
    required VoidCallback onPressed,
    required VoidCallback onInfoPressed,
  }) {
    final activeTheme = _playlistManager.currentTheme;
    final isSelected = color == Theme.of(context).colorScheme.primary;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        MetallicContainer(
          width: 50,
          height: 50,
          borderRadius: 25,
          shape: BoxShape.circle,
          theme: activeTheme,
          isHighlighted: isSelected,
          borderWidth: 1.0,
          child: IconButton(
            icon: Icon(icon, color: color, size: size),
            onPressed: onPressed,
          ),
        ),
        Positioned(
          top: -2,
          right: -2,
          child: GestureDetector(
            onTap: onInfoPressed,
            child: Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1B29),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white24, width: 0.8),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 1.5),
                  )
                ],
              ),
              child: Icon(
                Icons.info_outline_rounded,
                size: 9,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Route _createPremiumRoute(Widget page) {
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

  Widget _buildMiddleArea(SongModel song) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: _showLyrics
          ? LyricsWidget(key: ValueKey<int>(song.id), song: song)
          : _buildSpinningArt(song),
    );
  }

  void _showSleepTimerMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final activeTheme = _playlistManager.currentTheme;
        return StreamBuilder<Duration?>(
          stream: _audioHandler.sleepTimeRemainingStream,
          builder: (context, snapshot) {
            final remaining = snapshot.data;
            return SafeArea(
              child: MetallicContainer(
                theme: activeTheme,
                borderRadius: 24,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(8),
                child: Wrap(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Sleep Timer",
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          if (remaining != null)
                            Text(
                              "Remaining: ${remaining.inMinutes}:${(remaining.inSeconds % 60).toString().padLeft(2, '0')}",
                              style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                            ),
                        ],
                      ),
                    ),
                    const Divider(color: Colors.white10),
                    if (remaining != null)
                      ListTile(
                        leading: const Icon(Icons.timer_off_rounded, color: Colors.redAccent),
                        title: const Text("Turn Off Timer", style: TextStyle(color: Colors.redAccent)),
                        onTap: () {
                          _audioHandler.setSleepTimer(null);
                          Navigator.pop(context);
                        },
                      ),
                    ...[5, 10, 15, 30, 45, 60].map((minutes) {
                      return ListTile(
                        leading: const Icon(Icons.access_time_rounded, color: Colors.white70),
                        title: Text("$minutes Minutes"),
                        onTap: () {
                          _audioHandler.setSleepTimer(Duration(minutes: minutes));
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("Sleep timer set for $minutes minutes"),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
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

  void _showSpeedMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final activeTheme = _playlistManager.currentTheme;
        return StreamBuilder<double>(
          stream: _audioHandler.player.speedStream,
          builder: (context, snapshot) {
            final currentSpeed = snapshot.data ?? 1.0;
            return SafeArea(
              child: MetallicContainer(
                theme: activeTheme,
                borderRadius: 24,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(8),
                child: Wrap(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text(
                        "Playback Speed",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const Divider(color: Colors.white10),
                    ...[0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                      final isCurrent = (speed - currentSpeed).abs() < 0.05;
                      return ListTile(
                        leading: Icon(
                          Icons.speed_rounded,
                          color: isCurrent ? Theme.of(context).colorScheme.primary : Colors.white54,
                        ),
                        title: Text(
                          "${speed}x",
                          style: TextStyle(
                            color: isCurrent ? Theme.of(context).colorScheme.primary : Colors.white,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        onTap: () {
                          _audioHandler.setPlaybackSpeed(speed);
                          Navigator.pop(context);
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


}

// Dynamic deterministic shifting background gradient
class AnimatedGradientBackground extends StatefulWidget {
  final String title;
  final String artist;

  const AnimatedGradientBackground({
    super.key,
    required this.title,
    required this.artist,
  });

  @override
  State<AnimatedGradientBackground> createState() => _AnimatedGradientBackgroundState();
}

class _AnimatedGradientBackgroundState extends State<AnimatedGradientBackground> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 12),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _getColorFromHash(String str, int offset) {
    int hash = 0;
    for (int i = 0; i < str.length; i++) {
      hash = str.codeUnitAt(i) + ((hash << 5) - hash);
    }
    final double hue = ((hash + offset) % 360).abs().toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.45, 0.12).toColor(); // Dark vibrant HSL
  }

  @override
  Widget build(BuildContext context) {
    final color1 = _getColorFromHash(widget.title + widget.artist, 0);
    final color2 = _getColorFromHash(widget.title + widget.artist, 140);
    final color3 = const Color(0xFF0F0E17);

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final double t = _animation.value;
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(
                -1.0 + t * 0.4,
                -1.0 + (1.0 - t) * 0.4,
              ),
              end: Alignment(
                1.0 - t * 0.4,
                1.0 - (1.0 - t) * 0.4,
              ),
              colors: [color1, color2, color3],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

// Synced LRC & Custom Pasted static Lyrics Display Widget
class LyricsWidget extends StatefulWidget {
  final SongModel song;

  const LyricsWidget({super.key, required this.song});

  @override
  State<LyricsWidget> createState() => _LyricsWidgetState();
}

class _LyricsWidgetState extends State<LyricsWidget> {
  final AudioHandler _audioHandler = AudioHandler();
  final PlaylistManager _playlistManager = PlaylistManager();
  
  List<LrcLine> _lrcLines = [];
  String? _staticLyrics;
  bool _isLoading = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  @override
  void didUpdateWidget(covariant LyricsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.song.id != oldWidget.song.id) {
      _loadLyrics();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics() async {
    setState(() {
      _isLoading = true;
      _lrcLines = [];
      _staticLyrics = null;
    });

    try {
      // 1. Check for local .lrc file in the same directory
      final audioPath = widget.song.data;
      final lrcPath = audioPath.replaceAll(RegExp(r'\.[^.]+$'), '.lrc');
      final lrcFile = File(lrcPath);

      if (await lrcFile.exists()) {
        final lines = await lrcFile.readAsLines();
        final parsed = parseLrc(lines);
        if (parsed.isNotEmpty) {
          setState(() {
            _lrcLines = parsed;
            _isLoading = false;
          });
          return;
        }
      }

      // 2. Check for custom lyrics saved in the database
      final savedLyrics = _playlistManager.getCustomLyrics(widget.song.id);
      if (savedLyrics != null && savedLyrics.trim().isNotEmpty) {
        setState(() {
          _staticLyrics = savedLyrics;
          _isLoading = false;
        });
        return;
      }

      // 3. Try to fetch from LRCLIB online
      final cleanTitle = widget.song.title.trim();
      var cleanArtist = widget.song.artist?.trim() ?? "";
      if (cleanArtist.toLowerCase() == "<unknown>") {
        cleanArtist = "";
      }

      if (cleanTitle.isNotEmpty) {
        final data = await _fetchOnlineLyrics(cleanArtist, cleanTitle);
        if (data != null) {
          final synced = data['syncedLyrics'] as String?;
          final plain = data['plainLyrics'] as String?;

          if (synced != null && synced.trim().isNotEmpty) {
            // Save as local .lrc file
            try {
              await lrcFile.writeAsString(synced);
              final parsed = parseLrc(synced.split('\n'));
              if (parsed.isNotEmpty) {
                setState(() {
                  _lrcLines = parsed;
                  _isLoading = false;
                });
                return;
              }
            } catch (e) {
              // If writing to song folder fails (e.g. read-only system dir), save to local database instead
              print("Failed to save local .lrc file, falling back to database: $e");
              await _playlistManager.saveCustomLyrics(widget.song.id, synced);
              final parsed = parseLrc(synced.split('\n'));
              if (parsed.isNotEmpty) {
                setState(() {
                  _lrcLines = parsed;
                  _isLoading = false;
                });
                return;
              }
            }
          } else if (plain != null && plain.trim().isNotEmpty) {
            // Save plain lyrics to database
            await _playlistManager.saveCustomLyrics(widget.song.id, plain);
            setState(() {
              _staticLyrics = plain;
              _isLoading = false;
            });
            return;
          }
        }
      }
    } catch (e) {
      print("Error loading or fetching lyrics: $e");
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<Map<String, dynamic>?> _fetchOnlineLyrics(String artist, String title) async {
    final client = HttpClient();
    try {
      final uri = Uri.https('lrclib.net', '/api/get', {
        'artist_name': artist,
        'track_name': title,
      });
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 8));
      final response = await request.close();
      if (response.statusCode == 200) {
        final responseBody = await response.transform(utf8.decoder).join();
        return jsonDecode(responseBody) as Map<String, dynamic>;
      }
    } catch (e) {
      print("Error fetching online lyrics: $e");
    } finally {
      client.close();
    }
    return null;
  }

  List<LrcLine> parseLrc(List<String> lines) {
    final List<LrcLine> lrcLines = [];
    final regExp = RegExp(r'\[(\d+):(\d+)(?:\.(\d+))?\](.*)');
    
    for (final line in lines) {
      final match = regExp.firstMatch(line);
      if (match != null) {
        final min = int.parse(match.group(1)!);
        final sec = int.parse(match.group(2)!);
        final msStr = match.group(3) ?? "0";
        final ms = int.parse(msStr.length > 2 ? msStr.substring(0, 2) : msStr);
        final text = match.group(4)!.trim();
        
        final duration = Duration(
          minutes: min,
          seconds: sec,
          milliseconds: ms * 10,
        );
        lrcLines.add(LrcLine(duration, text));
      }
    }
    lrcLines.sort((a, b) => a.time.compareTo(b.time));
    return lrcLines;
  }

  void _showPasteLyricsDialog() {
    final controller = TextEditingController(text: _staticLyrics);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1B29),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Paste / Edit Lyrics"),
          content: TextField(
            controller: controller,
            maxLines: 10,
            style: const TextStyle(fontSize: 14, color: Colors.white),
            decoration: InputDecoration(
              hintText: "Enter song lyrics here...",
              border: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),
            ),
          ),
          actions: [
            TextButton(
              child: const Text("Cancel", style: TextStyle(color: Colors.white54)),
              onPressed: () => Navigator.pop(context),
            ),
            TextButton(
              child: Text("Save", style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
              onPressed: () async {
                await _playlistManager.saveCustomLyrics(widget.song.id, controller.text);
                Navigator.pop(context);
                _loadLyrics();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeTheme = _playlistManager.currentTheme;
    if (_isLoading) {
      return Center(
        child: SizedBox(
          width: 260,
          height: 260,
          child: Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary)),
        ),
      );
    }

    if (_lrcLines.isEmpty && _staticLyrics == null) {
      return MetallicContainer(
        width: 260,
        height: 260,
        borderRadius: 24,
        theme: activeTheme,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lyrics_rounded, size: 50, color: Colors.white24),
            const SizedBox(height: 12),
            const Text(
              "No lyrics found",
              style: TextStyle(color: Colors.white54, fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              "Add a .lrc file in the song folder or paste lyrics below.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white30, fontSize: 11),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: _showPasteLyricsDialog,
                  icon: const Icon(Icons.paste_rounded, size: 14),
                  label: const Text("Paste", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.08),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: _loadLyrics,
                  icon: const Icon(Icons.search_rounded, size: 14),
                  label: const Text("Search Online", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      );
    }
 
    if (_staticLyrics != null) {
      return MetallicContainer(
        width: 260,
        height: 260,
        borderRadius: 24,
        theme: activeTheme,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _staticLyrics!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.6),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _showPasteLyricsDialog,
                icon: Icon(Icons.edit_rounded, size: 16, color: Theme.of(context).colorScheme.primary),
                label: Text("Edit Lyrics", style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    }
 
    // Synced LRC lines
    return MetallicContainer(
      width: 260,
      height: 260,
      borderRadius: 24,
      theme: activeTheme,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: StreamBuilder<Duration>(
          stream: _audioHandler.player.positionStream,
          builder: (context, snapshot) {
            final position = snapshot.data ?? Duration.zero;

            int activeIndex = -1;
            for (int i = 0; i < _lrcLines.length; i++) {
              if (position >= _lrcLines[i].time) {
                activeIndex = i;
              } else {
                break;
              }
            }

            if (activeIndex != -1 && _scrollController.hasClients) {
              final targetOffset = activeIndex * 36.0 - 100.0;
              final maxScroll = _scrollController.position.maxScrollExtent;
              final clampedOffset = targetOffset.clamp(0.0, maxScroll);
              _scrollController.animateTo(
                clampedOffset,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }

            return ListView.builder(
              controller: _scrollController,
              itemCount: _lrcLines.length,
              padding: const EdgeInsets.symmetric(vertical: 100, horizontal: 16),
              itemBuilder: (context, index) {
                final line = _lrcLines[index];
                final isActive = index == activeIndex;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  child: Text(
                    line.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isActive ? Theme.of(context).colorScheme.primary : Colors.white30,
                      fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                      fontSize: isActive ? 15 : 13,
                    ),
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

class LrcLine {
  final Duration time;
  final String text;
  LrcLine(this.time, this.text);
}
