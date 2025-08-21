import '../models/media_info.dart';
import 'media_parser_service.dart';
import 'package:http/http.dart' as http;
import 'package:html/dom.dart' as dom;

class XParserService implements MediaParserService {
  @override
  bool canParse(String url) {
    return url.contains('twitter.com') ||
        url.contains('x.com') ||
        url.contains('pbs.twimg.com/media/');
  }

  @override
  Future<List<MediaInfo>> parse(String url) async {
    if (url.contains('pbs.twimg.com/media/')) {
      // 미디어 직접 링크 처리
      return _parseDirectMediaLink(url);
    } else {
      // 게시글 링크 처리 (fxtwitter.com 활용)
      return _parseTweetPost(url);
    }
  }

  List<MediaInfo> _parseDirectMediaLink(String url) {
    final uri = Uri.parse(url);
    final format = uri.queryParameters['format']?.toUpperCase() ?? 'JPG';

    final newQueryParameters = Map<String, String>.from(uri.queryParameters);
    newQueryParameters['name'] = 'orig';
    final downloadUrl = uri
        .replace(queryParameters: newQueryParameters)
        .toString();

    return [
      MediaInfo(
        id: uri.pathSegments.last,
        platform: 'X (Twitter)',
        mediaType: format,
        thumbnailUrl: url,
        downloadUrl: downloadUrl,
      ),
    ];
  }

  Future<List<MediaInfo>> _parseTweetPost(String url) async {
    final uri = Uri.parse(url);
    final scraperUri = uri.replace(host: 'fxtwitter.com');

    final response = await http.get(scraperUri);
    if (response.statusCode != 200) {
      throw Exception(
        '트윗 정보를 불러오는데 실패했습니다. Status code: ${response.statusCode}',
      );
    }

    final document = dom.Document.html(response.body);
    final List<MediaInfo> mediaList = [];

    // og:image 메타 태그를 모두 찾습니다.
    final imageElements = document.querySelectorAll(
      'meta[property="og:image"]',
    );

    for (final element in imageElements) {
      final imageUrl = element.attributes['content'];
      if (imageUrl != null) {
        // 이미지 링크 파싱 로직을 재사용합니다.
        mediaList.addAll(_parseDirectMediaLink(imageUrl));
      }
    }

    // og:video 메타 태그를 찾습니다.
    final videoElement = document.querySelector('meta[property="og:video"]');
    if (videoElement != null) {
      final videoUrl = videoElement.attributes['content'];
      if (videoUrl != null) {
        // 비디오가 있으면 기존 이미지 리스트를 지우고 비디오 정보만 추가합니다.
        mediaList.clear();
        mediaList.add(
          MediaInfo(
            id: Uri.parse(videoUrl).pathSegments.last,
            platform: 'X (Twitter)',
            mediaType: 'MP4',
            thumbnailUrl: imageElements.first.attributes['content'] ?? '',
            downloadUrl: videoUrl,
          ),
        );
      }
    }

    if (mediaList.isEmpty) {
      throw Exception('트윗에서 미디어를 찾을 수 없습니다.');
    }

    return mediaList;
  }
}
