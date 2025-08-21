import '../models/media_info.dart';
import 'media_parser_service.dart';

class YoutubeParserService implements MediaParserService {
  @override
  bool canParse(String url) {
    return url.contains('youtube.com') || url.contains('youtu.be');
  }

  @override
  Future<List<MediaInfo>> parse(String url) async {
    // YouTube Mock 데이터
    return [
      MediaInfo(
        id: 'yt-1',
        platform: 'YouTube',
        mediaType: 'MP4',
        thumbnailUrl: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
        downloadUrl: url,
      ),
    ];
  }
}
