/// Rich feature cards connected to one admin-managed What's New video story.
class WhatsNewStoryFeatureBundle {
  const WhatsNewStoryFeatureBundle({
    required this.storyId,
    required this.title,
    required this.items,
    this.description,
  });

  final int storyId;
  final String title;
  final String? description;
  final List<WhatsNewStoryFeature> items;

  factory WhatsNewStoryFeatureBundle.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return WhatsNewStoryFeatureBundle(
      storyId: int.tryParse('${json['story_id']}') ?? 0,
      title: (json['story_title'] ?? 'What’s New').toString(),
      description: _optional(json['story_description']),
      items: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(WhatsNewStoryFeature.fromJson)
                .where((item) => item.id > 0 && item.title.isNotEmpty)
                .toList(growable: false)
          : const [],
    );
  }
}

class WhatsNewStoryFeature {
  const WhatsNewStoryFeature({
    required this.id,
    required this.title,
    required this.description,
    required this.destination,
    required this.buttonLabel,
    this.coverUrl,
    this.videoUrl,
    this.videoSource,
    this.videoEmbedUrl,
  });

  final int id;
  final String title;
  final String description;
  final String destination;
  final String buttonLabel;
  final String? coverUrl;
  final String? videoUrl;
  final String? videoSource;
  final String? videoEmbedUrl;

  bool get hasVideo => videoUrl != null && videoUrl!.isNotEmpty;
  bool get hasDestination => destination.isNotEmpty && destination != 'none';

  factory WhatsNewStoryFeature.fromJson(Map<String, dynamic> json) {
    return WhatsNewStoryFeature(
      id: int.tryParse('${json['id']}') ?? 0,
      title: (json['title'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      destination: (json['explore_path'] ?? 'none').toString().trim(),
      buttonLabel: (json['button_label'] ?? 'Explore Feature')
          .toString()
          .trim(),
      coverUrl: _optional(json['cover_url']),
      videoUrl: _optional(json['video_url']),
      videoSource: _optional(json['video_source']),
      videoEmbedUrl: _optional(json['video_embed_url']),
    );
  }
}

String? _optional(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}
