import 'dart:async';
import 'dart:convert';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Song {
  final String id;
  final String title;
  final String artist;
  final String assetPath;
  final Duration? duration;
  bool isFavorite;

  Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.assetPath,
    this.duration,
    this.isFavorite = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'assetPath': assetPath,
    'duration': duration?.inMilliseconds,
    'isFavorite': isFavorite,
  };

  factory Song.fromJson(Map<String, dynamic> json) => Song(
    id: json['id'],
    title: json['title'],
    artist: json['artist'],
    assetPath: json['assetPath'],
    duration: json['duration'] != null 
        ? Duration(milliseconds: json['duration']) 
        : null,
    isFavorite: json['isFavorite'] ?? false,
  );

  Song copyWith({
    String? id,
    String? title,
    String? artist,
    String? assetPath,
    Duration? duration,
    bool? isFavorite,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      assetPath: assetPath ?? this.assetPath,
      duration: duration ?? this.duration,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}

enum PlayerState { stopped, playing, paused, buffering }
enum RepeatMode { off, one, all }
enum ShuffleMode { off, on }

class AudioPlayerService {
  static final AudioPlayerService _instance = AudioPlayerService._internal();
  factory AudioPlayerService() => _instance;
  AudioPlayerService._internal();

  final AudioPlayer _player = AudioPlayer();
  late AudioSession _audioSession;
  
  // Playlist and current state
  List<Song> _playlist = [];
  List<Song> _originalPlaylist = [];
  int _currentIndex = 0;
  RepeatMode _repeatMode = RepeatMode.off;
  ShuffleMode _shuffleMode = ShuffleMode.off;
  
  // Streams for UI updates
  final BehaviorSubject<PlayerState> _playerStateSubject = 
      BehaviorSubject<PlayerState>.seeded(PlayerState.stopped);
  final BehaviorSubject<Song?> _currentSongSubject = 
      BehaviorSubject<Song?>.seeded(null);
  final BehaviorSubject<Duration> _positionSubject = 
      BehaviorSubject<Duration>.seeded(Duration.zero);
  final BehaviorSubject<Duration?> _durationSubject = 
      BehaviorSubject<Duration?>.seeded(null);
  final BehaviorSubject<double> _volumeSubject = 
      BehaviorSubject<double>.seeded(1.0);
  final BehaviorSubject<RepeatMode> _repeatModeSubject = 
      BehaviorSubject<RepeatMode>.seeded(RepeatMode.off);
  final BehaviorSubject<ShuffleMode> _shuffleModeSubject = 
      BehaviorSubject<ShuffleMode>.seeded(ShuffleMode.off);
  final BehaviorSubject<List<Song>> _playlistSubject = 
      BehaviorSubject<List<Song>>.seeded([]);

  // Public streams
  Stream<PlayerState> get playerStateStream => _playerStateSubject.stream;
  Stream<Song?> get currentSongStream => _currentSongSubject.stream;
  Stream<Duration> get positionStream => _positionSubject.stream;
  Stream<Duration?> get durationStream => _durationSubject.stream;
  Stream<double> get volumeStream => _volumeSubject.stream;
  Stream<RepeatMode> get repeatModeStream => _repeatModeSubject.stream;
  Stream<ShuffleMode> get shuffleModeStream => _shuffleModeSubject.stream;
  Stream<List<Song>> get playlistStream => _playlistSubject.stream;

  // Getters
  PlayerState get playerState => _playerStateSubject.value;
  Song? get currentSong => _currentSongSubject.value;
  Duration get position => _positionSubject.value;
  Duration? get duration => _durationSubject.value;
  double get volume => _volumeSubject.value;
  RepeatMode get repeatMode => _repeatModeSubject.value;
  ShuffleMode get shuffleMode => _shuffleModeSubject.value;
  List<Song> get playlist => _playlistSubject.value;
  List<Song> get favoritesSongs => _playlist.where((song) => song.isFavorite).toList();
  bool get isPlaying => playerState == PlayerState.playing;
  bool get isPaused => playerState == PlayerState.paused;
  bool get canGoNext => _playlist.isNotEmpty;
  bool get canGoPrevious => _playlist.isNotEmpty;

  Future<void> initialize() async {
    try {
      // Initialize audio session
      _audioSession = await AudioSession.instance;
      await _audioSession.configure(AudioSessionConfiguration.music());
      
      // Load saved settings first
      await _loadSettings();
      
      // Initialize default playlist
      await _initializeDefaultPlaylist();
      
      // Setup player listeners
      _setupPlayerListeners();
      
      // Auto-start the background audio session
      await _startAudioSession();
      
      print('AudioPlayerService initialized successfully');
    } catch (e) {
      print('Error initializing AudioPlayerService: $e');
    }
  }

  Future<void> _startAudioSession() async {
    try {
      // Start the audio session in the background
      await _audioSession.setActive(true);
      
      // Load the first song if available
      if (_playlist.isNotEmpty) {
        await _loadCurrentSong();
      }
    } catch (e) {
      print('Error starting audio session: $e');
    }
  }

  Future<void> _initializeDefaultPlaylist() async {
    // Load saved playlist first
    await _loadPlaylistFromStorage();
    
    // If no saved playlist, create default
    if (_playlist.isEmpty) {
      _playlist = [
        Song(
          id: '1',
          title: 'Sunset Dreams',
          artist: 'Chill Vibes',
          assetPath: 'assets/audio/music.mp3',
        ),
        Song(
          id: '2',
          title: 'Ocean Waves',
          artist: 'Nature Sounds',
          assetPath: 'assets/audio/music2.mp3',
        ),
        Song(
          id: '3',
          title: 'Mountain Echo',
          artist: 'Ambient Music',
          assetPath: 'assets/audio/music3.mp3',
        ),
      ];
      
      _originalPlaylist = List.from(_playlist);
      await _savePlaylistToStorage();
    }
    
    _playlistSubject.add(_playlist);
    if (_playlist.isNotEmpty) {
      _currentSongSubject.add(_playlist[_currentIndex.clamp(0, _playlist.length - 1)]);
    }
  }

  void _setupPlayerListeners() {
    // Player state changes
    _player.playerStateStream.listen((playerState) {
      final isPlaying = playerState.playing;
      final processingState = playerState.processingState;
      
      if (processingState == ProcessingState.loading || 
          processingState == ProcessingState.buffering) {
        _playerStateSubject.add(PlayerState.buffering);
      } else if (!isPlaying) {
        _playerStateSubject.add(PlayerState.paused);
      } else {
        _playerStateSubject.add(PlayerState.playing);
      }
    });

    // Position updates
    _player.positionStream.listen((position) {
      _positionSubject.add(position);
    });

    // Duration updates
    _player.durationStream.listen((duration) {
      _durationSubject.add(duration);
    });

    // Volume updates
    _player.volumeStream.listen((volume) {
      _volumeSubject.add(volume);
    });

    // Listen for song completion
    _player.processingStateStream.listen((processingState) {
      if (processingState == ProcessingState.completed) {
        _onSongCompleted();
      }
    });
  }

  Future<void> _onSongCompleted() async {
    switch (_repeatMode) {
      case RepeatMode.one:
        // Repeat current song
        await seekTo(Duration.zero);
        await play();
        break;
      case RepeatMode.all:
        // Move to next song, loop back to start if at end
        await next();
        break;
      case RepeatMode.off:
        // Move to next song, stop if at end
        if (_currentIndex < _playlist.length - 1) {
          await next();
        } else {
          await stop();
        }
        break;
    }
  }

  Future<void> loadPlaylist(List<Song> songs, {int startIndex = 0}) async {
    try {
      _originalPlaylist = List.from(songs);
      _playlist = List.from(songs);
      _currentIndex = startIndex.clamp(0, songs.length - 1);
      
      if (_shuffleMode == ShuffleMode.on) {
        await _shufflePlaylist();
      }
      
      _playlistSubject.add(_playlist);
      await _savePlaylistToStorage();
      
      if (_playlist.isNotEmpty) {
        await _loadCurrentSong();
      }
    } catch (e) {
      print('Error loading playlist: $e');
    }
  }

  Future<void> _loadCurrentSong() async {
    if (_playlist.isEmpty || _currentIndex >= _playlist.length) return;
    
    try {
      final song = _playlist[_currentIndex];
      _currentSongSubject.add(song);
      
      await _player.setAsset(song.assetPath);
      await _saveSettings();
    } catch (e) {
      print('Error loading song: $e');
    }
  }

  Future<void> play() async {
    try {
      await _player.play();
    } catch (e) {
      print('Error playing: $e');
    }
  }

  Future<void> pause() async {
    try {
      await _player.pause();
    } catch (e) {
      print('Error pausing: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
      _playerStateSubject.add(PlayerState.stopped);
    } catch (e) {
      print('Error stopping: $e');
    }
  }

  Future<void> togglePlayPause() async {
    if (isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> next() async {
    if (_playlist.isEmpty) return;
    
    _currentIndex = (_currentIndex + 1) % _playlist.length;
    
    await _loadCurrentSong();
    if (isPlaying) {
      await play();
    }
  }

  Future<void> previous() async {
    if (_playlist.isEmpty) return;
    
    _currentIndex = _currentIndex <= 0 ? _playlist.length - 1 : _currentIndex - 1;
    
    await _loadCurrentSong();
    if (isPlaying) {
      await play();
    }
  }

  Future<void> seekTo(Duration position) async {
    try {
      await _player.seek(position);
    } catch (e) {
      print('Error seeking: $e');
    }
  }

  Future<void> setVolume(double volume) async {
    try {
      volume = volume.clamp(0.0, 1.0);
      await _player.setVolume(volume);
      await _saveSettings();
    } catch (e) {
      print('Error setting volume: $e');
    }
  }

  Future<void> setRepeatMode(RepeatMode mode) async {
    _repeatMode = mode;
    _repeatModeSubject.add(mode);
    await _saveSettings();
  }

  Future<void> toggleRepeatMode() async {
    switch (_repeatMode) {
      case RepeatMode.off:
        await setRepeatMode(RepeatMode.one);
        break;
      case RepeatMode.one:
        await setRepeatMode(RepeatMode.all);
        break;
      case RepeatMode.all:
        await setRepeatMode(RepeatMode.off);
        break;
    }
  }

  Future<void> setShuffleMode(ShuffleMode mode) async {
    _shuffleMode = mode;
    _shuffleModeSubject.add(mode);
    
    if (mode == ShuffleMode.on) {
      await _shufflePlaylist();
    } else {
      await _unshufflePlaylist();
    }
    
    await _saveSettings();
  }

  Future<void> toggleShuffleMode() async {
    final newMode = _shuffleMode == ShuffleMode.off 
        ? ShuffleMode.on 
        : ShuffleMode.off;
    await setShuffleMode(newMode);
  }

  Future<void> _shufflePlaylist() async {
    if (_playlist.isEmpty) return;
    
    final currentSong = _currentIndex < _playlist.length ? _playlist[_currentIndex] : null;
    _playlist.shuffle();
    
    // Keep current song at current position if possible
    if (currentSong != null) {
      final newIndex = _playlist.indexWhere((song) => song.id == currentSong.id);
      if (newIndex != -1) {
        _currentIndex = newIndex;
      }
    }
    
    _playlistSubject.add(_playlist);
  }

  Future<void> _unshufflePlaylist() async {
    if (_originalPlaylist.isEmpty) return;
    
    final currentSong = _currentIndex < _playlist.length ? _playlist[_currentIndex] : null;
    _playlist = List.from(_originalPlaylist);
    
    // Find current song in original playlist
    if (currentSong != null) {
      final newIndex = _playlist.indexWhere((song) => song.id == currentSong.id);
      if (newIndex != -1) {
        _currentIndex = newIndex;
      }
    }
    
    _playlistSubject.add(_playlist);
  }

  Future<void> playAtIndex(int index) async {
    if (index < 0 || index >= _playlist.length) return;
    
    _currentIndex = index;
    await _loadCurrentSong();
    await play();
  }

  Future<void> toggleFavorite(String songId) async {
    final songIndex = _playlist.indexWhere((song) => song.id == songId);
    if (songIndex != -1) {
      _playlist[songIndex] = _playlist[songIndex].copyWith(
        isFavorite: !_playlist[songIndex].isFavorite,
      );
      
      // Update original playlist too
      final originalIndex = _originalPlaylist.indexWhere((song) => song.id == songId);
      if (originalIndex != -1) {
        _originalPlaylist[originalIndex] = _originalPlaylist[originalIndex].copyWith(
          isFavorite: !_originalPlaylist[originalIndex].isFavorite,
        );
      }
      
      _playlistSubject.add(_playlist);
      await _savePlaylistToStorage();
      
      // Update current song if it's the one being favorited
      if (_currentIndex == songIndex) {
        _currentSongSubject.add(_playlist[songIndex]);
      }
    }
  }

  Future<void> playFavorites() async {
    final favorites = favoritesSongs;
    if (favorites.isEmpty) return;
    
    // Find the first favorite in the current playlist
    final firstFavoriteIndex = _playlist.indexWhere((song) => song.isFavorite);
    if (firstFavoriteIndex != -1) {
      await playAtIndex(firstFavoriteIndex);
    }
  }

  Future<void> restoreFullPlaylist() async {
    try {
      if (_originalPlaylist.isNotEmpty) {
        final currentSongData = currentSong;
        _playlist = List.from(_originalPlaylist);
        
        // Find current song in restored playlist
        if (currentSongData != null) {
          final newIndex = _playlist.indexWhere((song) => song.id == currentSongData.id);
          if (newIndex != -1) {
            _currentIndex = newIndex;
          } else {
            _currentIndex = 0;
          }
        }
        
        _playlistSubject.add(_playlist);
        await _savePlaylistToStorage();
      }
    } catch (e) {
      print('Error restoring full playlist: $e');
    }
  }

  Future<void> playAll() async {
    try {
      // Make sure we have the full playlist
      await restoreFullPlaylist();
      
      if (_playlist.isNotEmpty) {
        _currentIndex = 0;
        await _loadCurrentSong();
        await play();
      }
    } catch (e) {
      print('Error playing all: $e');
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('currentIndex', _currentIndex);
      await prefs.setInt('repeatMode', _repeatMode.index);
      await prefs.setInt('shuffleMode', _shuffleMode.index);
      await prefs.setDouble('volume', volume);
    } catch (e) {
      print('Error saving settings: $e');
    }
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentIndex = prefs.getInt('currentIndex') ?? 0;
      
      final repeatModeIndex = prefs.getInt('repeatMode') ?? 0;
      _repeatMode = RepeatMode.values[repeatModeIndex.clamp(0, RepeatMode.values.length - 1)];
      _repeatModeSubject.add(_repeatMode);
      
      final shuffleModeIndex = prefs.getInt('shuffleMode') ?? 0;
      _shuffleMode = ShuffleMode.values[shuffleModeIndex.clamp(0, ShuffleMode.values.length - 1)];
      _shuffleModeSubject.add(_shuffleMode);
      
      final savedVolume = prefs.getDouble('volume') ?? 1.0;
      await _player.setVolume(savedVolume);
    } catch (e) {
      print('Error loading settings: $e');
    }
  }

  Future<void> _savePlaylistToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final playlistJson = _playlist.map((song) => song.toJson()).toList();
      await prefs.setString('playlist', jsonEncode(playlistJson));
      
      final originalPlaylistJson = _originalPlaylist.map((song) => song.toJson()).toList();
      await prefs.setString('originalPlaylist', jsonEncode(originalPlaylistJson));
    } catch (e) {
      print('Error saving playlist: $e');
    }
  }

  Future<void> _loadPlaylistFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final playlistString = prefs.getString('playlist');
      final originalPlaylistString = prefs.getString('originalPlaylist');
      
      if (playlistString != null) {
        final List<dynamic> playlistJson = jsonDecode(playlistString);
        _playlist = playlistJson.map((json) => Song.fromJson(json)).toList();
      }
      
      if (originalPlaylistString != null) {
        final List<dynamic> originalPlaylistJson = jsonDecode(originalPlaylistString);
        _originalPlaylist = originalPlaylistJson.map((json) => Song.fromJson(json)).toList();
      }
    } catch (e) {
      print('Error loading playlist: $e');
    }
  }

  Future<void> dispose() async {
    await _player.dispose();
    await _playerStateSubject.close();
    await _currentSongSubject.close();
    await _positionSubject.close();
    await _durationSubject.close();
    await _volumeSubject.close();
    await _repeatModeSubject.close();
    await _shuffleModeSubject.close();
    await _playlistSubject.close();
  }
}
