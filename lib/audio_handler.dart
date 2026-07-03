import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:rxdart/rxdart.dart';

class PositionData {
  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;

  PositionData(this.position, this.bufferedPosition, this.duration);
}

class AudioHandler {
  // Singleton pattern
  static final AudioHandler _instance = AudioHandler._internal();
  factory AudioHandler() => _instance;
  
  late final AudioPlayer _player;
  AndroidEqualizer? _equalizer;
  
  List<SongModel> _queue = [];
  int _currentIndex = -1;

  Timer? _sleepCountdownTimer;
  DateTime? _sleepTargetTime;
  final BehaviorSubject<Duration?> _sleepTimeRemainingSubject = BehaviorSubject<Duration?>.seeded(null);



  AudioHandler._internal() {
    // Only initialize AndroidEqualizer pipeline on Android to prevent crashes on other platforms
    if (Platform.isAndroid) {
      _equalizer = AndroidEqualizer();
      _player = AudioPlayer(
        audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer!]),
      );
    } else {
      _player = AudioPlayer();
    }
  }

  AudioPlayer get player => _player;
  AndroidEqualizer? get equalizer => _equalizer;
  List<SongModel> get queue => _queue;
  int get currentIndex => _currentIndex;

  SongModel? get currentSong => _currentIndex >= 0 && _currentIndex < _queue.length ? _queue[_currentIndex] : null;

  // Stream of the current playing song index
  final BehaviorSubject<int> _currentIndexSubject = BehaviorSubject<int>.seeded(-1);
  Stream<int> get currentIndexStream => _currentIndexSubject.stream;

  // Stream of the current playlist/queue
  final BehaviorSubject<List<SongModel>> _queueSubject = BehaviorSubject<List<SongModel>>.seeded([]);
  Stream<List<SongModel>> get queueStream => _queueSubject.stream;

  Stream<Duration?> get sleepTimeRemainingStream => _sleepTimeRemainingSubject.stream;
  Duration? get sleepTimeRemaining => _sleepTimeRemainingSubject.value;


  double get playbackSpeed => _player.speed;

  void setSleepTimer(Duration? duration) {
    _sleepCountdownTimer?.cancel();
    _sleepCountdownTimer = null;
    _sleepTargetTime = null;
    _sleepTimeRemainingSubject.add(null);

    if (duration == null) return;

    _sleepTargetTime = DateTime.now().add(duration);
    _sleepTimeRemainingSubject.add(duration);

    _sleepCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepTargetTime == null) {
        timer.cancel();
        return;
      }

      final remaining = _sleepTargetTime!.difference(DateTime.now());
      if (remaining.inSeconds <= 0) {
        pause();
        setSleepTimer(null);
      } else {
        _sleepTimeRemainingSubject.add(remaining);
      }
    });
  }

  // Combine position streams using RxDart
  Stream<PositionData> get positionDataStream => Rx.combineLatest3<Duration, Duration, Duration?, PositionData>(
        _player.positionStream,
        _player.bufferedPositionStream,
        _player.durationStream,
        (position, bufferedPosition, duration) => PositionData(
          position,
          bufferedPosition,
          duration ?? Duration.zero,
        ),
      );

  AudioSource _createAudioSource(SongModel song) {
    return AudioSource.file(
      song.data,
      tag: MediaItem(
        id: song.id.toString(),
        album: song.album ?? "Unknown Album",
        title: song.title,
        artist: song.artist ?? "Unknown Artist",
        duration: Duration(milliseconds: song.duration ?? 0),
        artUri: Uri.parse('content://media/external/audio/media/${song.id}/albumart'),
      ),
    );
  }

  // Initialize playback with a list of songs and an initial index
  Future<void> setPlaylist(List<SongModel> songs, int initialIndex) async {
    _queue = List.from(songs);
    _currentIndex = initialIndex;
    _queueSubject.add(_queue);
    _currentIndexSubject.add(_currentIndex);

    if (_queue.isEmpty || _currentIndex < 0 || _currentIndex >= _queue.length) return;

    try {
      // Create ConcatenatingAudioSource for seamless gapless playback
      final audioSources = _queue.map(_createAudioSource).toList();
      await _player.setAudioSource(
        ConcatenatingAudioSource(children: audioSources),
        initialIndex: _currentIndex,
      );
      
      // Listen to player index changes to update our internal index
      _player.currentIndexStream.listen((index) {
        if (index != null) {
          _currentIndex = index;
          _currentIndexSubject.add(index);
        }
      });
      
      play();
    } catch (e) {
      print("Error loading playlist: $e");
    }
  }

  void play() => _player.play();
  void pause() => _player.pause();
  void seek(Duration position) => _player.seek(position);
  void stop() => _player.stop();

  void skipToNext() {
    if (_player.hasNext) {
      _player.seekToNext();
    } else if (_queue.isNotEmpty) {
      // Loop back to start if repeat is enabled or just wrap around
      _player.seek(Duration.zero, index: 0);
    }
  }

  void skipToPrevious() {
    if (_player.hasPrevious) {
      _player.seekToPrevious();
    } else if (_queue.isNotEmpty) {
      // Jump to the end of the queue
      _player.seek(Duration.zero, index: _queue.length - 1);
    }
  }

  Future<void> toggleShuffle() async {
    final enable = !_player.shuffleModeEnabled;
    await _player.setShuffleModeEnabled(enable);
  }

  Future<void> toggleRepeat() async {
    switch (_player.loopMode) {
      case LoopMode.off:
        await _player.setLoopMode(LoopMode.all);
        break;
      case LoopMode.all:
        await _player.setLoopMode(LoopMode.one);
        break;
      case LoopMode.one:
        await _player.setLoopMode(LoopMode.off);
        break;
    }
  }

  // --- Queue Manager Actions ---

  Future<void> addSongToQueue(SongModel song) async {
    if (_player.audioSource is ConcatenatingAudioSource) {
      final source = _player.audioSource as ConcatenatingAudioSource;
      try {
        await source.add(_createAudioSource(song));
        _queue.add(song);
        _queueSubject.add(_queue);
      } catch (e) {
        print("Error adding to queue: $e");
      }
    }
  }

  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    if (_player.audioSource is ConcatenatingAudioSource) {
      final source = _player.audioSource as ConcatenatingAudioSource;
      
      // Correct newIndex for reordering shift
      var targetIndex = newIndex;
      if (targetIndex > oldIndex) {
        targetIndex -= 1;
      }
      
      try {
        await source.move(oldIndex, targetIndex);
        
        // Update local memory list
        final song = _queue.removeAt(oldIndex);
        _queue.insert(targetIndex, song);
        _queueSubject.add(_queue);
      } catch (e) {
        print("Error moving queue item: $e");
      }
    }
  }

  Future<void> removeQueueItem(int index) async {
    if (_player.audioSource is ConcatenatingAudioSource) {
      final source = _player.audioSource as ConcatenatingAudioSource;
      try {
        await source.removeAt(index);
        
        // Update local memory list
        _queue.removeAt(index);
        _queueSubject.add(_queue);
        
        // If we removed the last item and queue is empty
        if (_queue.isEmpty) {
          _currentIndex = -1;
          _currentIndexSubject.add(-1);
        }
      } catch (e) {
        print("Error removing queue item: $e");
      }
    }
  }

  void skipForward15() {
    final newPos = _player.position + const Duration(seconds: 15);
    seek(newPos);
  }

  void skipBackward15() {
    final newPos = _player.position - const Duration(seconds: 15);
    seek(newPos);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    await _player.setSpeed(speed);
  }



  Future<void> toggleSmartShuffle() async {
    final enable = !_player.shuffleModeEnabled;
    if (enable && _queue.isNotEmpty) {
      final List<SongModel> shuffled = List.from(_queue);
      shuffled.shuffle();
      
      final List<SongModel> smartList = [];
      if (shuffled.isNotEmpty) {
        smartList.add(shuffled.removeAt(0));
      }
      
      while (shuffled.isNotEmpty) {
        int foundIndex = -1;
        for (int i = 0; i < shuffled.length; i++) {
          if (shuffled[i].artist != smartList.last.artist) {
            foundIndex = i;
            break;
          }
        }
        if (foundIndex == -1) {
          foundIndex = 0;
        }
        smartList.add(shuffled.removeAt(foundIndex));
      }
      
      await setPlaylist(smartList, 0);
      await _player.setShuffleModeEnabled(true);
    } else {
      await _player.setShuffleModeEnabled(false);
    }
  }

  void dispose() {
    _sleepCountdownTimer?.cancel();
    _player.dispose();
    _currentIndexSubject.close();
    _queueSubject.close();
    _sleepTimeRemainingSubject.close();
  }
}
