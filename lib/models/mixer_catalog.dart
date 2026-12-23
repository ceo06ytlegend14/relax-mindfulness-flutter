import 'package:flutter/material.dart';

/// Presentation metadata shared by the landing page and the Sounds tab.
/// Every card has a real recording or stream; never add a card without one.
class MixerTrack {
  const MixerTrack(
    this.emoji,
    this.name,
    this.description,
    this.color, {
    this.artwork,
  });
  final String emoji, name, description;
  final Color color;
  final String? artwork;

  /// Decorative cover art, not a photograph of the recording's location.
  /// Related sounds may share a cover; every card has a local image.
  String get coverAsset {
    if (artwork != null) return artwork!;
    final specific = mixerTrackCovers[name];
    if (specific != null) return specific;
    for (final category in mixerCategories) {
      if (category.tracks.any((track) => track.name == name)) {
        return mixerCategoryCovers[category.id]!;
      }
    }
    return 'assets/images/mixer/noise_cover.webp';
  }
}

const mixerCategoryCovers = <String, String>{
  'rain': 'assets/images/mixer/soft_rain.webp',
  'nature': 'assets/images/mixer/rain_leaves.webp',
  'places': 'assets/images/mixer/rain_window.webp',
  'transport': 'assets/images/mixer/urban_rain.webp',
  'things': 'assets/images/mixer/rain_roof.webp',
  'noise': 'assets/images/mixer/noise_cover.webp',
  'solfeggio': 'assets/images/mixer/tones_cover.webp',
};

const mixerTrackCovers = <String, String>{
  'Rain on Leaves': 'assets/images/mixer/rain_leaves.webp',
  'Urban Rain': 'assets/images/mixer/urban_rain.webp',
  'Heavy Rain': 'assets/images/mixer/heavy_rain.webp',
  'Ocean Waves': 'assets/images/sleep/moonlit_shore.webp',
  'Mountain Stream': 'assets/images/mixer/soft_rain.webp',
  'Waterfall': 'assets/images/mixer/heavy_rain.webp',
  'Campfire': 'assets/images/sleep/campfire.webp',
  'Fireplace': 'assets/images/sleep/campfire.webp',
  'Woodland Morning': 'assets/images/meditate/morning.webp',
  'Boat Deck': 'assets/images/player/lake_dawn.webp',
  'Coffee Shop': 'assets/images/sleep/continue_listening.webp',
  'Crickets': 'assets/images/sleep/night_forest.webp',
  'Meadow Breeze': 'assets/images/mixer/light_drizzle.webp',
  'Temple Bowl': 'assets/images/mixer/tones_cover.webp',
  'Bamboo Chimes': 'assets/images/mixer/rain_leaves.webp',
};

class MixerCategory {
  const MixerCategory(this.id, this.emoji, this.label, this.tracks);
  final String id, emoji, label;
  final List<MixerTrack> tracks;
}

const mixerCategories = <MixerCategory>[
  MixerCategory('rain', '🌧️', 'Rain', [
    MixerTrack(
      '🌧️',
      'Soft Rain',
      'Gentle Downpour',
      Color(0xFF42A5F5),
      artwork: 'assets/images/mixer/soft_rain.webp',
    ),
    MixerTrack(
      '⛈️',
      'Thunderstorm',
      'Distant Low Rumble',
      Color(0xFF5C6BC0),
      artwork: 'assets/images/mixer/thunderstorm.webp',
    ),
    MixerTrack(
      '🪟',
      'Rain on Window',
      'Soft Drops on Glass',
      Color(0xFF29B6F6),
      artwork: 'assets/images/mixer/rain_window.webp',
    ),
    MixerTrack(
      '🏠',
      'Rain on Roof',
      'Raindrops on a Car Roof',
      Color(0xFF0288D1),
      artwork: 'assets/images/mixer/rain_roof.webp',
    ),
    MixerTrack(
      '🌂',
      'Rain on Umbrella',
      'Rhythmic Pitter Patter',
      Color(0xFF039BE5),
      artwork: 'assets/images/mixer/rain_umbrella.webp',
    ),
    MixerTrack(
      '⛺',
      'Rain on Tent',
      'Wilderness Camping Rain',
      Color(0xFF00ACC1),
      artwork: 'assets/images/mixer/rain_tent.webp',
    ),
    MixerTrack(
      '🍃',
      'Rain on Leaves',
      'Forest Canopy Drizzle',
      Color(0xFF26A69A),
    ),
    MixerTrack('🏙️', 'Urban Rain', 'City Street Rainfall', Color(0xFF78909C)),
    MixerTrack(
      '🌧️',
      'Heavy Rain',
      'Continuous Pouring Storm',
      Color(0xFF1E88E5),
    ),
  ]),
  MixerCategory('nature', '🌲', 'Nature', [
    MixerTrack('🌊', 'Ocean Waves', 'Rolling Pacific Tide', Color(0xFF26A69A)),
    MixerTrack(
      '🏞️',
      'Mountain Stream',
      'Meandering Woodland Stream',
      Color(0xFF66BB6A),
    ),
    MixerTrack('🐦', 'Forest Birds', 'Morning Canopy Chirp', Color(0xFF9CCC65)),
    MixerTrack(
      '🌄',
      'Woodland Morning',
      'Wood Thrush & Woodland Birds',
      Color(0xFFA9CD9D),
    ),
    MixerTrack('🔥', 'Campfire', 'Warm Crackling Wood Logs', Color(0xFFFF7043)),
    MixerTrack(
      '🪵',
      'Fireplace',
      'Indoor Crackles & Sizzle',
      Color(0xFFE6AD7B),
    ),
    MixerTrack(
      '💨',
      'Wind in Trees',
      'Calm Mountain Breeze',
      Color(0xFF78909C),
    ),
    MixerTrack('🦗', 'Crickets', 'Night Meadow Symphony', Color(0xFF8D6E63)),
    MixerTrack('🌊', 'Waterfall', 'Majestic Cascade Spray', Color(0xFF00BCD4)),
    MixerTrack('🐸', 'Frogs', 'Serene Marshland Night', Color(0xFF4CAF50)),
    MixerTrack(
      '🌾',
      'Meadow Breeze',
      'Wind Across an Open Field',
      Color(0xFFAED581),
    ),
  ]),
  MixerCategory('places', '🪷', 'Places', [
    MixerTrack('☕', 'Coffee Shop', 'Gentle Ambient Chatter', Color(0xFF8D6E63)),
    MixerTrack('📚', 'Library', 'Silent Study Sanctuary', Color(0xFF5D4037)),
    MixerTrack(
      '🏢',
      'Office Ambience',
      'Low Productivity Hum',
      Color(0xFF78909C),
    ),
    MixerTrack('🥣', 'Temple Bowl', 'Zen Monastery Gong', Color(0xFFAB47BC)),
  ]),
  MixerCategory('transport', '🚆', 'Transport', [
    MixerTrack(
      '✈️',
      'Airplane Cabin',
      'Soothing White Noise Cruise',
      Color(0xFF0288D1),
    ),
    MixerTrack('⛵', 'Boat Deck', 'Nighttime Rope Creaks', Color(0xFF0097A7)),
    MixerTrack(
      '⛵',
      'Sailing Ship',
      'Rigging Breeze & Swell',
      Color(0xFF00838F),
    ),
    MixerTrack(
      '🛣️',
      'Highway Traffic',
      'Distant Asphalt Roll',
      Color(0xFF607D8B),
    ),
  ]),
  MixerCategory('things', '⚙️', 'Things', [
    MixerTrack(
      '🕰️',
      'Clock Ticking',
      'Steady Rhythmic Pendulum',
      Color(0xFF78909C),
    ),
    MixerTrack(
      '⌨️',
      'Keyboard Typing',
      'Soft Mechanical Keys',
      Color(0xFF546E7A),
    ),
    MixerTrack(
      '🧺',
      'Washing Machine',
      'Gentle Laundry Rinsing',
      Color(0xFF0288D1),
    ),
    MixerTrack(
      '📻',
      'Vinyl Crackle',
      'Warm Analog Nostalgia',
      Color(0xFF8D6E63),
    ),
    MixerTrack(
      '🎋',
      'Bamboo Chimes',
      'Pentatonic Wind Chimes',
      Color(0xFF26C6DA),
    ),
  ]),
  MixerCategory('noise', '🔊', 'Noise', [
    MixerTrack(
      '⚪',
      'White Noise',
      'Full Spectrum Flat Noise',
      Color(0xFFCFD8DC),
    ),
    MixerTrack(
      '🌸',
      'Pink Noise',
      'Balanced Waterfall Spectrum',
      Color(0xFFF48FB1),
    ),
    MixerTrack(
      '🤎',
      'Brown Noise',
      'Deep Low Frequency Rumble',
      Color(0xFF8D6E63),
    ),
    MixerTrack('🔵', 'Blue Noise', 'High Pitch Crisp Hiss', Color(0xFF64B5F6)),
    MixerTrack('💜', 'Violet Noise', 'Ultra Crisp Shimmer', Color(0xFFBA68C8)),
  ]),
  MixerCategory('solfeggio', '🎧', 'Tones', [
    MixerTrack(
      '💤',
      'Delta Deep Sleep',
      'Low Binaural Tone',
      Color(0xFF3F51B5),
    ),
    MixerTrack(
      '⚡',
      'Alpha Focus Flow',
      'Steady Binaural Tone',
      Color(0xFFFFC107),
    ),
    MixerTrack(
      '🌌',
      'Gamma Insight',
      'Bright Binaural Tone',
      Color(0xFF9C27B0),
    ),
  ]),
];

Iterable<MixerTrack> get allMixerTracks =>
    mixerCategories.expand((category) => category.tracks);
