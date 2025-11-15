import 'package:flutter/material.dart';
import 'audio_player_service.dart';

class MusicListScreen extends StatefulWidget {
  const MusicListScreen({super.key});

  @override
  State<MusicListScreen> createState() => _MusicListScreenState();
}

class _MusicListScreenState extends State<MusicListScreen>
    with SingleTickerProviderStateMixin {
  late AudioPlayerService _audioService;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _audioService = AudioPlayerService();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        elevation: 0,
        title: const Text(
          'Music Library',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.deepPurple,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(icon: Icon(Icons.library_music), text: 'All Songs'),
            Tab(icon: Icon(Icons.favorite), text: 'Favorites'),
            Tab(icon: Icon(Icons.queue_music), text: 'Now Playing'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAllSongsTab(),
          _buildFavoritesTab(),
          _buildNowPlayingTab(),
        ],
      ),
    );
  }

  Widget _buildAllSongsTab() {
    return StreamBuilder<List<Song>>(
      stream: _audioService.playlistStream,
      builder: (context, snapshot) {
        final songs = snapshot.data ?? [];

        if (songs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.music_off, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No songs available',
                  style: TextStyle(color: Colors.grey, fontSize: 18),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            // Quick Actions
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await _audioService.setShuffleMode(ShuffleMode.on);
                        await _audioService.playAtIndex(0);
                      },
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Shuffle All'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _audioService.playAtIndex(0),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Play All'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Songs List
            Expanded(
              child: ListView.builder(
                itemCount: songs.length,
                itemBuilder: (context, index) {
                  final song = songs[index];
                  return _buildSongTile(song, index);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFavoritesTab() {
    return StreamBuilder<List<Song>>(
      stream: _audioService.playlistStream,
      builder: (context, snapshot) {
        final allSongs = snapshot.data ?? [];
        final favoriteSongs =
            allSongs.where((song) => song.isFavorite).toList();

        if (favoriteSongs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.favorite_border, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No favorite songs yet',
                  style: TextStyle(color: Colors.grey, fontSize: 18),
                ),
                SizedBox(height: 8),
                Text(
                  'Tap the heart icon on songs to add them to favorites',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            // Favorites Header
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.favorite, color: Colors.red, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    '${favoriteSongs.length} Favorite Songs',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: () => _audioService.playFavorites(),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Play'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            // Favorites List
            Expanded(
              child: ListView.builder(
                itemCount: favoriteSongs.length,
                itemBuilder: (context, index) {
                  final song = favoriteSongs[index];
                  final originalIndex = allSongs.indexWhere(
                    (s) => s.id == song.id,
                  );
                  return _buildSongTile(song, originalIndex);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildNowPlayingTab() {
    return StreamBuilder<Song?>(
      stream: _audioService.currentSongStream,
      builder: (context, currentSongSnapshot) {
        return StreamBuilder<List<Song>>(
          stream: _audioService.playlistStream,
          builder: (context, playlistSnapshot) {
            final songs = playlistSnapshot.data ?? [];
            final currentSong = currentSongSnapshot.data;

            if (songs.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.queue_music, size: 64, color: Colors.grey),
                    SizedBox(height: 16),
                    Text(
                      'No songs in queue',
                      style: TextStyle(color: Colors.grey, fontSize: 18),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: [
                // Queue Header
                Container(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.queue_music,
                        color: Colors.deepPurple,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Queue • ${songs.length} songs',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      StreamBuilder<ShuffleMode>(
                        stream: _audioService.shuffleModeStream,
                        builder: (context, snapshot) {
                          final isShuffled = snapshot.data == ShuffleMode.on;
                          return IconButton(
                            onPressed: _audioService.toggleShuffleMode,
                            icon: Icon(
                              Icons.shuffle,
                              color:
                                  isShuffled ? Colors.deepPurple : Colors.grey,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                // Queue List
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: songs.length,
                    onReorder: (oldIndex, newIndex) {
                      // Handle reordering if needed
                    },
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      final isCurrentSong = currentSong?.id == song.id;

                      return _buildQueueSongTile(song, index, isCurrentSong);
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSongTile(Song song, int index) {
    return StreamBuilder<Song?>(
      stream: _audioService.currentSongStream,
      builder: (context, snapshot) {
        final isCurrentSong = snapshot.data?.id == song.id;

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color:
                isCurrentSong
                    ? Colors.deepPurple.withOpacity(0.2)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: ListTile(
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.deepPurple.shade400,
                    Colors.deepPurple.shade600,
                  ],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isCurrentSong ? Icons.equalizer : Icons.music_note,
                color: Colors.white,
                size: 24,
              ),
            ),
            title: Text(
              song.title,
              style: TextStyle(
                color: isCurrentSong ? Colors.deepPurple : Colors.white,
                fontWeight: isCurrentSong ? FontWeight.bold : FontWeight.normal,
                fontSize: 16,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              song.artist,
              style: TextStyle(color: Colors.grey[400], fontSize: 14),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _audioService.toggleFavorite(song.id),
                  icon: Icon(
                    song.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: song.isFavorite ? Colors.red : Colors.grey,
                  ),
                ),
                IconButton(
                  onPressed: () {
                    _showSongMenu(context, song, index);
                  },
                  icon: const Icon(Icons.more_vert, color: Colors.grey),
                ),
              ],
            ),
            onTap: () => _audioService.playAtIndex(index),
          ),
        );
      },
    );
  }

  Widget _buildQueueSongTile(Song song, int index, bool isCurrentSong) {
    return Container(
      key: ValueKey(song.id),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color:
            isCurrentSong
                ? Colors.deepPurple.withOpacity(0.3)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isCurrentSong ? Colors.deepPurple : Colors.grey[800],
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child:
                isCurrentSong
                    ? const Icon(
                      Icons.play_arrow,
                      color: Colors.white,
                      size: 20,
                    )
                    : Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
          ),
        ),
        title: Text(
          song.title,
          style: TextStyle(
            color: isCurrentSong ? Colors.deepPurple : Colors.white,
            fontWeight: isCurrentSong ? FontWeight.bold : FontWeight.normal,
            fontSize: 16,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          song.artist,
          style: TextStyle(color: Colors.grey[400], fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(Icons.drag_handle, color: Colors.grey[600]),
        onTap: () => _audioService.playAtIndex(index),
      ),
    );
  }

  void _showSongMenu(BuildContext context, Song song, int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (context) => Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Song Info
                Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.deepPurple.shade400,
                            Colors.deepPurple.shade600,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.music_note,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            song.artist,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Actions
                ListTile(
                  leading: const Icon(Icons.play_arrow, color: Colors.white),
                  title: const Text(
                    'Play Now',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    _audioService.playAtIndex(index);
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  leading: Icon(
                    song.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: song.isFavorite ? Colors.red : Colors.white,
                  ),
                  title: Text(
                    song.isFavorite
                        ? 'Remove from Favorites'
                        : 'Add to Favorites',
                    style: const TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    _audioService.toggleFavorite(song.id);
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.queue_music, color: Colors.white),
                  title: const Text(
                    'Add to Queue',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    // Add to queue functionality
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
    );
  }
}
