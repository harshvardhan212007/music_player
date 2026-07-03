import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'library_screen.dart';
import 'playlist_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.auraplayer.music.channel.audio',
    androidNotificationChannelName: 'Aura Music Playback',
    androidNotificationOngoing: true,
  );

  // Set preferred orientations and system status bar styling
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.black,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  
  runApp(const MusicPlayerApp());
}

class MusicPlayerApp extends StatelessWidget {
  const MusicPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppTheme>(
      stream: PlaylistManager().themeStream,
      builder: (context, snapshot) {
        final theme = snapshot.data ?? PlaylistManager.themes[0];
        return MaterialApp(
          title: 'Aura Player',
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark(useMaterial3: true).copyWith(
            scaffoldBackgroundColor: theme.background,
            colorScheme: ColorScheme.dark(
              primary: theme.primary,
              secondary: theme.secondary,
              surface: theme.surface,
              background: theme.background,
            ),
            textTheme: const TextTheme(
              titleLarge: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, color: Colors.white),
              bodyLarge: TextStyle(fontFamily: 'Outfit', color: Color(0xFFA7A9BE)),
              bodyMedium: TextStyle(fontFamily: 'Outfit', color: Color(0xFFA7A9BE)),
            ),
          ),
          home: const PermissionGateway(),
        );
      },
    );
  }
}

class PermissionGateway extends StatefulWidget {
  const PermissionGateway({super.key});

  @override
  State<PermissionGateway> createState() => _PermissionGatewayState();
}

class _PermissionGatewayState extends State<PermissionGateway> {
  bool _permissionGranted = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    // Request permission based on platform version
    // Android 13+ requires READ_MEDIA_AUDIO, while older versions require READ_EXTERNAL_STORAGE
    final status = await Permission.audio.status;
    final storageStatus = await Permission.storage.status;

    if (status.isGranted || storageStatus.isGranted) {
      setState(() {
        _permissionGranted = true;
        _checking = false;
      });
    } else {
      setState(() {
        _checking = false;
      });
    }
  }

  Future<void> _requestPermission() async {
    final status = await Permission.audio.request();
    if (status.isGranted) {
      setState(() {
        _permissionGranted = true;
      });
      return;
    }

    final storageStatus = await Permission.storage.request();
    if (storageStatus.isGranted) {
      setState(() {
        _permissionGranted = true;
      });
    } else if (status.isPermanentlyDenied || storageStatus.isPermanentlyDenied) {
      openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
        ),
      );
    }

    if (_permissionGranted) {
      return const LibraryScreen();
    }

    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              primaryColor.withOpacity(0.12),
              Theme.of(context).colorScheme.background,
            ],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: MetallicContainer(
              theme: PlaylistManager().currentTheme,
              borderRadius: 24,
              isHighlighted: true,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.music_note_rounded,
                    size: 80,
                    color: primaryColor,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Aura Music Player',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'To enjoy your offline music collection, Aura needs permission to read audio files on your device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Color(0xFFA7A9BE),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 36),
                  ElevatedButton(
                    onPressed: _requestPermission,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 5,
                    ),
                    child: const Text(
                      'Grant Access',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
