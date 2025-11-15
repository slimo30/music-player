import 'package:flutter/material.dart';
import 'background_service.dart';
import 'audio_player_service.dart';
import 'music_list_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await initializeService();
  } catch (e) {
    print('Error initializing background service: $e');
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Pro Music Player',
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        cardTheme: CardTheme(
          color: const Color(0xFF1E1E1E),
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      home: const AudioPlayerPage(),
    );
  }
}

class AudioPlayerPage extends StatefulWidget {
  const AudioPlayerPage({super.key});

  @override
  State<AudioPlayerPage> createState() => _AudioPlayerPageState();
}

class _AudioPlayerPageState extends State<AudioPlayerPage> with TickerProviderStateMixin {
  late AudioPlayerService _audioService;
  late AnimationController _albumArtController;
  late AnimationController _playButtonController;
  bool _showVolumeSlider = false;
  
  @override
  void initState() {
    super.initState();
    _audioService = AudioPlayerService();
    _initializeAudioService();
    
    _albumArtController = AnimationController(
      duration: const Duration(seconds: 20),
      vsync: this,
    );
    
    _playButtonController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    // Listen to player state to control animations
    _audioService.playerStateStream.listen((state) {
      if (state == PlayerState.playing) {
        _albumArtController.repeat();
        _playButtonController.forward();
      } else {
        _albumArtController.stop();
        _playButtonController.reverse();
      }
    });
  }

  Future<void> _initializeAudioService() async {
    try {
      await _audioService.initialize();
    } catch (e) {
      print('Error initializing audio service: $e');
    }
  }

  @override
  void dispose() {
    _albumArtController.dispose();
    _playButtonController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return '0:00';
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes);
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _buildAlbumArt(),
                    const SizedBox(height: 30),
                    _buildSongInfo(),
                    const SizedBox(height: 30),
                    _buildProgressSection(),
                    const SizedBox(height: 30),
                    _buildPlaybackControls(),
                    const SizedBox(height: 30),
                    _buildSecondaryControls(),
                    if (_showVolumeSlider) ...[
                      const SizedBox(height: 20),
                      _buildVolumeControl(),
                    ],
                  ],
                ),
              ),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Pro Music Player',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Row(
            children: [
              StreamBuilder<List<Song>>(
                stream: _audioService.playlistStream,
                builder: (context, snapshot) {
                  final favorites = (snapshot.data ?? []).where((s) => s.isFavorite).length;
                  return IconButton(
                    onPressed: () => _audioService.playFavorites(),
                    icon: Stack(
                      children: [
                        const Icon(Icons.favorite, color: Colors.red, size: 28),
                        if (favorites > 0)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              child: Text(
                                '$favorites',
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const MusicListScreen()),
                  );
                },
                icon: const Icon(Icons.library_music, color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAlbumArt() {
    return StreamBuilder<Song?>(
      stream: _audioService.currentSongStream,
      builder: (context, snapshot) {
        final song = snapshot.data;
        return Stack(
          alignment: Alignment.center,
          children: [
            RotationTransition(
              turns: _albumArtController,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      Colors.deepPurple.shade400,
                      Colors.deepPurple.shade800,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.deepPurple.withOpacity(0.3),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.music_note,
                  size: 100,
                  color: Colors.white,
                ),
              ),
            ),
            if (song != null)
              Positioned(
                bottom: 20,
                right: 20,
                child: GestureDetector(
                  onTap: () => _audioService.toggleFavorite(song.id),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      song.isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: song.isFavorite ? Colors.red : Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSongInfo() {
    return StreamBuilder<Song?>(
      stream: _audioService.currentSongStream,
      builder: (context, snapshot) {
        final song = snapshot.data;
        return Column(
          children: [
            Text(
              song?.title ?? 'No song selected',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Text(
              song?.artist ?? 'Unknown Artist',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[400],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressSection() {
    return StreamBuilder<Duration>(
      stream: _audioService.positionStream,
      builder: (context, positionSnapshot) {
        return StreamBuilder<Duration?>(
          stream: _audioService.durationStream,
          builder: (context, durationSnapshot) {
            final position = positionSnapshot.data ?? Duration.zero;
            final duration = durationSnapshot.data;
            final progress = duration != null && duration.inMilliseconds > 0
                ? position.inMilliseconds / duration.inMilliseconds
                : 0.0;

            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: Colors.deepPurple,
                    inactiveTrackColor: Colors.grey[600],
                    thumbColor: Colors.deepPurple,
                    overlayColor: Colors.deepPurple.withAlpha(32),
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                  ),
                  child: Slider(
                    value: progress.clamp(0.0, 1.0),
                    onChanged: (value) {
                      if (duration != null) {
                        final newPosition = Duration(
                          milliseconds: (value * duration.inMilliseconds).round(),
                        );
                        _audioService.seekTo(newPosition);
                      }
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(position),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        _formatDuration(duration),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPlaybackControls() {
    return StreamBuilder<PlayerState>(
      stream: _audioService.playerStateStream,
      builder: (context, snapshot) {
        final state = snapshot.data ?? PlayerState.stopped;
        final isPlaying = state == PlayerState.playing;
        final isBuffering = state == PlayerState.buffering;

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              onPressed: _audioService.canGoPrevious ? _audioService.previous : null,
              icon: const Icon(Icons.skip_previous),
              iconSize: 48,
              color: _audioService.canGoPrevious ? Colors.white : Colors.grey,
            ),
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Colors.deepPurple.shade400,
                    Colors.deepPurple.shade600,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.deepPurple.withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: IconButton(
                onPressed: isBuffering ? null : _audioService.togglePlayPause,
                icon: isBuffering
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Icon(
                          isPlaying ? Icons.pause : Icons.play_arrow,
                          key: ValueKey(isPlaying),
                          size: 36,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
            IconButton(
              onPressed: _audioService.canGoNext ? _audioService.next : null,
              icon: const Icon(Icons.skip_next),
              iconSize: 48,
              color: _audioService.canGoNext ? Colors.white : Colors.grey,
            ),
          ],
        );
      },
    );
  }

  Widget _buildSecondaryControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        StreamBuilder<ShuffleMode>(
          stream: _audioService.shuffleModeStream,
          builder: (context, snapshot) {
            final shuffleMode = snapshot.data ?? ShuffleMode.off;
            return IconButton(
              onPressed: _audioService.toggleShuffleMode,
              icon: Icon(
                Icons.shuffle,
                color: shuffleMode == ShuffleMode.on 
                    ? Colors.deepPurple 
                    : Colors.grey[600],
              ),
              iconSize: 28,
            );
          },
        ),
        StreamBuilder<RepeatMode>(
          stream: _audioService.repeatModeStream,
          builder: (context, snapshot) {
            final repeatMode = snapshot.data ?? RepeatMode.off;
            IconData icon;
            Color color;
            
            switch (repeatMode) {
              case RepeatMode.off:
                icon = Icons.repeat;
                color = Colors.grey[600]!;
                break;
              case RepeatMode.one:
                icon = Icons.repeat_one;
                color = Colors.deepPurple;
                break;
              case RepeatMode.all:
                icon = Icons.repeat;
                color = Colors.deepPurple;
                break;
            }
            
            return IconButton(
              onPressed: _audioService.toggleRepeatMode,
              icon: Icon(icon, color: color),
              iconSize: 28,
            );
          },
        ),
        IconButton(
          onPressed: () {
            setState(() {
              _showVolumeSlider = !_showVolumeSlider;
            });
          },
          icon: Icon(
            _showVolumeSlider ? Icons.volume_up : Icons.volume_down,
            color: Colors.white,
          ),
          iconSize: 28,
        ),
      ],
    );
  }

  Widget _buildVolumeControl() {
    return StreamBuilder<double>(
      stream: _audioService.volumeStream,
      builder: (context, snapshot) {
        final volume = snapshot.data ?? 1.0;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.volume_down, color: Colors.white70),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Colors.deepPurple,
                            inactiveTrackColor: Colors.grey[600],
                            thumbColor: Colors.deepPurple,
                            overlayColor: Colors.deepPurple.withAlpha(32),
                          ),
                          child: Slider(
                            value: volume,
                            onChanged: _audioService.setVolume,
                          ),
                        ),
                      ),
                      const Icon(Icons.volume_up, color: Colors.white70),
                    ],
                  ),
                  Text(
                    'Volume: ${(volume * 100).round()}%',
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const MusicListScreen()),
                );
              },
              icon: const Icon(Icons.library_music),
              label: const Text('Music Library'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          StreamBuilder<List<Song>>(
            stream: _audioService.playlistStream,
            builder: (context, snapshot) {
              final favorites = (snapshot.data ?? []).where((s) => s.isFavorite).length;
              return ElevatedButton.icon(
                onPressed: favorites > 0 ? _audioService.playFavorites : null,
                icon: const Icon(Icons.favorite),
                label: Text('Favorites ($favorites)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: favorites > 0 ? Colors.red : Colors.grey[800],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
