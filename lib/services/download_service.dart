import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/media_info.dart';
import 'gallery_service.dart';

/// 다운로드 진행 상태를 알리기 위한 콜백 타입 정의
/// [mediaId]는 진행률을 추적할 미디어의 고유 ID입니다.
/// [received]는 현재까지 받은 바이트 수입니다.
/// [total]은 전체 파일 크기입니다.
typedef DownloadProgressCallback =
    void Function(String mediaId, int received, int total);

class DownloadService {
  final Dio _dio = Dio();

  /// 주어진 [MediaInfo]를 사용하여 미디어를 다운로드합니다.
  ///
  /// 다운로드 진행 상황은 [onProgress] 콜백을 통해 전달됩니다.
  /// 성공 시 저장된 파일의 경로를 반환하고, 실패 시 예외를 던집니다.
  Future<String> downloadMedia(
    MediaInfo media, {
    required DownloadProgressCallback onProgress,
  }) async {
    // 1. 원본 파일명 가져오기 시도 (실패 시 기존 방식으로 대체)
    final fileName = await _getOriginalFilename(media);

    // 2. 파일을 임시 디렉토리에 다운로드합니다.
    final tempDir = await getTemporaryDirectory();
    final tempPath = '${tempDir.path}/$fileName';

    await _dio.download(
      media.downloadUrl,
      tempPath,
      onReceiveProgress: (received, total) =>
          onProgress(media.id, received, total),
    );

    // 3. 임시 파일을 갤러리(앨범)에 저장합니다.
    final bool success = await GalleryService.saveToGallery(tempPath);

    // 4. 임시 파일을 삭제합니다.
    final tempFile = File(tempPath);
    if (await tempFile.exists()) {
      await tempFile.delete();
    }

    if (success) {
      // 성공 시 파일 이름을 반환합니다.
      return fileName;
    } else {
      throw Exception("앨범에 파일을 저장하는데 실패했습니다.");
    }
  }

  /// HTTP HEAD 요청을 보내 Content-Disposition 헤더에서 원본 파일명을 추출합니다.
  ///
  /// 헤더가 없거나 파싱에 실패하면 기존 방식대로 파일명을 생성하여 반환합니다.
  Future<String> _getOriginalFilename(MediaInfo media) async {
    try {
      final response = await _dio.head(media.downloadUrl);
      final contentDisposition = response.headers.value('content-disposition');

      if (contentDisposition != null) {
        // 예: attachment; filename="cool_image.jpg"
        final regExp = RegExp('filename="([^"]+)"');
        final match = regExp.firstMatch(contentDisposition);
        if (match != null && match.group(1) != null) {
          return Uri.decodeComponent(match.group(1)!);
        }
      }
    } catch (e) {
      // ignore: empty_catches
      // HEAD 요청 실패, 타임아웃, 또는 헤더 파싱 오류 등은 무시하고 대체 로직으로 넘어갑니다.
    }

    // 대체 로직: 파서가 미리 준비한 media.id와 media.mediaType을 조합하여 파일명 생성
    final id = media.id;
    final extension = media.mediaType.toLowerCase();
    return '$id.$extension';
  }
}
