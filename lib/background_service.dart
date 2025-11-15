import 'package:flutter_background_service/flutter_background_service.dart';
import 'audio_player_service.dart';

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      isForegroundMode: false, // Set to false to avoid foreground service requirement
      autoStart: false, // Manual start to ensure proper initialization
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
  
  // Start the service after configuration
  await service.startService();
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  AudioPlayerService? audioService;
  
  try {
    audioService = AudioPlayerService();
    await audioService.initialize();
    
    // Listen for stop service
    service.on('stopService').listen((event) async {
      try {
        await audioService?.stop();
        await audioService?.dispose();
        service.stopSelf();
      } catch (e) {
        print('Error stopping service: $e');
        service.stopSelf();
      }
    });
    
    // Service control events
    service.on('play').listen((event) async {
      try {
        await audioService?.play();
      } catch (e) {
        print('Error playing: $e');
      }
    });

    service.on('pause').listen((event) async {
      try {
        await audioService?.pause();
      } catch (e) {
        print('Error pausing: $e');
      }
    });

    service.on('next').listen((event) async {
      try {
        await audioService?.next();
      } catch (e) {
        print('Error skipping next: $e');
      }
    });

    service.on('previous').listen((event) async {
      try {
        await audioService?.previous();
      } catch (e) {
        print('Error skipping previous: $e');
      }
    });

    service.on('togglePlayPause').listen((event) async {
      try {
        await audioService?.togglePlayPause();
      } catch (e) {
        print('Error toggling play/pause: $e');
      }
    });

    service.on('setVolume').listen((event) async {
      try {
        if (event != null) {
          final volume = event['volume'] as double?;
          if (volume != null && audioService != null) {
            await audioService.setVolume(volume);
          }
        }
      } catch (e) {
        print('Error setting volume: $e');
      }
    });

    service.on('toggleShuffle').listen((event) async {
      try {
        await audioService?.toggleShuffleMode();
      } catch (e) {
        print('Error toggling shuffle: $e');
      }
    });

    service.on('toggleRepeat').listen((event) async {
      try {
        await audioService?.toggleRepeatMode();
      } catch (e) {
        print('Error toggling repeat: $e');
      }
    });

    service.on('seek').listen((event) async {
      try {
        if (event != null) {
          final position = event['position'] as int?;
          if (position != null && audioService != null) {
            await audioService.seekTo(Duration(milliseconds: position));
          }
        }
      } catch (e) {
        print('Error seeking: $e');
      }
    });

    service.on('playAt').listen((event) async {
      try {
        if (event != null) {
          final index = event['index'] as int?;
          if (index != null && audioService != null) {
            await audioService.playAtIndex(index);
          }
        }
      } catch (e) {
        print('Error playing at index: $e');
      }
    });

    service.on('toggleFavorite').listen((event) async {
      try {
        if (event != null) {
          final songId = event['songId'] as String?;
          if (songId != null && audioService != null) {
            await audioService.toggleFavorite(songId);
          }
        }
      } catch (e) {
        print('Error toggling favorite: $e');
      }
    });
    
    print('Background service started successfully');
    
  } catch (e) {
    print('Error initializing background service: $e');
  }
}

@pragma('vm:entry-point')
bool onIosBackground(ServiceInstance service) {
  print('iOS background service running');
  return true;
}
