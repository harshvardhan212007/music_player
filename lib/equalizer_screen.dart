import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'audio_handler.dart';
import 'playlist_manager.dart';

class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  final AudioHandler _audioHandler = AudioHandler();
  
  bool _isEnabled = false;
  AndroidEqualizerParameters? _params;
  List<AndroidEqualizerBand> _bands = [];
  double _minDb = -15.0;
  double _maxDb = 15.0;

  final Map<String, List<double>> _presets = {
    'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost': [6.0, 4.0, 0.0, 0.0, 0.0],
    'Vocal Boost': [-2.0, 0.0, 4.0, 4.0, 1.0],
    'Pop': [2.0, 1.0, 0.0, -1.0, 2.0],
    'Rock': [4.0, 2.5, -1.5, 2.0, 3.5],
    'Electronic': [5.0, 3.0, 0.0, 2.0, 4.0],
  };
  String _selectedPreset = 'Flat';

  Color get _primaryColor => Theme.of(context).colorScheme.primary;

  @override
  void initState() {
    super.initState();
    _loadEqualizer();
  }

  Future<void> _loadEqualizer() async {
    final eq = _audioHandler.equalizer;
    if (eq == null) return;

    try {
      final enabled = await eq.enabled;
      final params = await eq.parameters;
      final bands = await params.bands;
      
      setState(() {
        _isEnabled = enabled;
        _params = params;
        _bands = bands;
        _minDb = params.minDecibels;
        _maxDb = params.maxDecibels;
      });
    } catch (e) {
      print("Error loading equalizer parameters: $e");
    }
  }

  Future<void> _toggleEqualizer(bool value) async {
    final eq = _audioHandler.equalizer;
    if (eq == null) return;

    await eq.setEnabled(value);
    setState(() {
      _isEnabled = value;
    });
  }

  Future<void> _setBandGain(AndroidEqualizerBand band, double gain) async {
    if (!_isEnabled) return;
    await band.setGain(gain);
    setState(() {
      _selectedPreset = 'Custom';
    });
  }

  Future<void> _applyPreset(String name) async {
    if (!_isEnabled || _bands.isEmpty) return;
    final presetGains = _presets[name];
    if (presetGains == null) return;

    // Apply the preset gains to each band.
    // If the device has more/fewer bands than our preset count, we align them proportionally.
    for (int i = 0; i < _bands.length; i++) {
      final gainIndex = (i * presetGains.length / _bands.length).floor();
      final gain = presetGains[gainIndex];
      // Clamp to device safety limits
      final clampedGain = gain.clamp(_minDb, _maxDb);
      await _bands[i].setGain(clampedGain);
    }

    setState(() {
      _selectedPreset = name;
    });
  }

  @override
  Widget build(BuildContext context) {
    final eqSupported = _audioHandler.equalizer != null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Background Gradient matching active theme primary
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
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 24),
                  if (!eqSupported)
                    _buildUnsupportedState()
                  else
                    Expanded(
                      child: Column(
                        children: [
                          _buildOnOffSwitch(),
                          const SizedBox(height: 24),
                          _buildPresetsList(),
                          const SizedBox(height: 32),
                          Expanded(child: _buildBandSliders()),
                        ],
                      ),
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
            'EQUALIZER',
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

  Widget _buildUnsupportedState() {
    return const Expanded(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.equalizer_rounded, size: 80, color: Colors.white24),
            SizedBox(height: 16),
            Text(
              'Equalizer Unavailable',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white70),
            ),
            SizedBox(height: 8),
            Text(
              'Hardware audio effects are only supported on physical Android devices.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.white30),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnOffSwitch() {
    final activeTheme = PlaylistManager().currentTheme;
    return MetallicContainer(
      theme: activeTheme,
      borderRadius: 20,
      isHighlighted: _isEnabled,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Equalizer Toggle',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Switch(
            value: _isEnabled,
            activeColor: _primaryColor,
            activeTrackColor: _primaryColor.withOpacity(0.3),
            onChanged: _toggleEqualizer,
          ),
        ],
      ),
    );
  }

  Widget _buildPresetsList() {
    final activeTheme = PlaylistManager().currentTheme;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: _isEnabled ? 1.0 : 0.4,
      child: AbsorbPointer(
        absorbing: !_isEnabled,
        child: SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: _presets.keys.map((name) {
              final isSelected = _selectedPreset == name;
              return Container(
                margin: const EdgeInsets.only(right: 10),
                child: GestureDetector(
                  onTap: () => _applyPreset(name),
                  child: MetallicContainer(
                    theme: activeTheme,
                    isHighlighted: isSelected,
                    borderRadius: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      name,
                      style: TextStyle(
                        color: isSelected ? Colors.white : const Color(0xFFA7A9BE),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildBandSliders() {
    if (_bands.isEmpty) {
      return Center(child: CircularProgressIndicator(color: _primaryColor));
    }
 
    final activeTheme = PlaylistManager().currentTheme;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: _isEnabled ? 1.0 : 0.3,
      child: AbsorbPointer(
        absorbing: !_isEnabled,
        child: ListView.builder(
          itemCount: _bands.length,
          physics: const NeverScrollableScrollPhysics(),
          itemBuilder: (context, index) {
            final band = _bands[index];
            final gain = band.gain;
            final frequencyHz = band.centerFrequency;
            final freqString = frequencyHz >= 1000 
                ? '${(frequencyHz / 1000).toStringAsFixed(1)} kHz' 
                : '$frequencyHz Hz';
 
            return MetallicContainer(
              theme: activeTheme,
              borderRadius: 12,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 70,
                    child: Text(
                      freqString,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: gain,
                      min: _minDb,
                      max: _maxDb,
                      activeColor: _primaryColor,
                      inactiveColor: Colors.white12,
                      onChanged: (val) {
                        _setBandGain(band, val);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 50,
                    child: Text(
                      '${gain.toStringAsFixed(1)} dB',
                      textAlign: TextAlign.end,
                      style: const TextStyle(color: Color(0xFFA7A9BE), fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
