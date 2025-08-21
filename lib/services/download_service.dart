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
    // 1. 파일을 임시 디렉토리에 다운로드합니다.
    final tempDir = await getTemporaryDirectory();
    // 파일 이름에 확장자가 없던 문제를 해결합니다.
    // mediaType을 사용하여 .jpg, .mp4 등의 확장자를 붙여줍니다.
    final id = Uri.parse(media.downloadUrl).pathSegments.last;
    final extension = media.mediaType.toLowerCase();
    final fileName = '$id.$extension';
    final tempPath = '${tempDir.path}/$fileName';

    print(
      'id: ${media.id}, downloadUrl: ${media.downloadUrl},fileName: ${fileName}, tempPath:${tempPath}',
    );
    await _dio.download(
      media.downloadUrl,
      tempPath,
      onReceiveProgress: (received, total) =>
          onProgress(media.id, received, total),
    );

    // 2. 임시 파일을 갤러리(앨범)에 저장합니다.
    final bool success = await GalleryService.saveToGallery(tempPath);

    // 3. 임시 파일을 삭제합니다.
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
}
