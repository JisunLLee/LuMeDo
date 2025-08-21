import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

import '../models/media_info.dart';
import '../services/media_fetch_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Dio _dio = Dio();
  final MediaFetchService _mediaFetchService = MediaFetchService();
  final TextEditingController _urlController = TextEditingController();
  String _statusMessage = "";
  bool _isLoading = false;
  List<MediaInfo> _mediaInfoList = [];
  // 다운로드 진행 상태를 추적. key: media.id, value: progress (0.0 ~ 1.0)
  final Map<String, double> _downloadProgress = {};

  // URL을 분석하여 미디어 정보를 가져오는 함수
  Future<void> _fetchMediaInfo() async {
    final String url = _urlController.text.trim();
    if (url.isEmpty) {
      setState(() {
        _statusMessage = "URL을 입력해주세요!";
        _mediaInfoList.clear();
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = "미디어 정보 가져오는 중...";
      _mediaInfoList.clear();
    });

    try {
      final List<MediaInfo> fetchedList = await _mediaFetchService
          .fetchMediaInfo(url);

      setState(() {
        _mediaInfoList = fetchedList;
        _statusMessage = "${fetchedList.length}개의 미디어를 찾았습니다.";
      });
    } catch (e) {
      setState(() {
        _statusMessage = "오류: ${e.toString().replaceFirst("Exception: ", "")}";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 개별 미디어를 다운로드하는 함수 (UI 연결용)
  Future<void> _downloadMediaItem(MediaInfo media) async {
    // 이미 다운로드 중이거나 완료되었으면 다시 시작하지 않음
    if (_downloadProgress.containsKey(media.id) &&
        _downloadProgress[media.id]! >= 0 &&
        _downloadProgress[media.id]! < 1.0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('이미 다운로드 중입니다.')));
      return;
    }

    try {
      // 1. 저장할 경로 가져오기 (Android/iOS 호환)
      // getExternalDownloadsDirectory()는 사용자가 접근 가능한 'Downloads' 폴더를 반환합니다.
      final Directory? dir = await getExternalStorageDirectory();
      if (dir == null) {
        throw Exception("다운로드 폴더를 찾을 수 없습니다. 저장 권한을 확인해주세요.");
      }

      // 2. 파일명 생성 (URL에서 마지막 부분을 가져오거나 고유 ID 사용)
      final uri = Uri.parse(media.downloadUrl);
      final String fileName = uri.pathSegments.last;
      final String savePath = '${dir.path}/$fileName';

      setState(() {
        _downloadProgress[media.id] = 0.0; // 다운로드 시작 표시
      });

      // 3. Dio를 사용하여 파일 다운로드
      await _dio.download(
        media.downloadUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            if (mounted) {
              setState(() {
                // 진행률 업데이트
                _downloadProgress[media.id] = received / total;
              });
            }
          }
        },
      );

      if (mounted) {
        setState(() {
          _downloadProgress[media.id] = 1.0; // 다운로드 완료 표시
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('다운로드 완료: $fileName')));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloadProgress[media.id] = -1.0; // 오류 표시
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('다운로드 실패: ${e.toString()}')));
      }
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("미디어 다운로더"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // URL 입력 필드와 정보 가져오기 버튼
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: "다운로드할 링크 입력",
                hintText: "유튜브, X, 인스타그램 링크",
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _isLoading ? null : _fetchMediaInfo,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(fontSize: 16),
              ),
              child: const Text("미디어 정보 가져오기"),
            ),
            const SizedBox(height: 20),

            // 로딩 인디케이터 또는 상태 메시지 표시
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_statusMessage.isNotEmpty && _mediaInfoList.isEmpty)
              Center(child: Text(_statusMessage))
            else if (_mediaInfoList.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(
                  _statusMessage,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),

            // 가져온 미디어 정보 리스트 표시
            Expanded(
              child: ListView.builder(
                itemCount: _mediaInfoList.length,
                itemBuilder: (context, index) {
                  final media = _mediaInfoList[index];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    margin: const EdgeInsets.symmetric(vertical: 8.0),
                    child: ListTile(
                      leading: SizedBox(
                        width: 80,
                        height: 80,
                        child: Image.network(
                          media.thumbnailUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value:
                                    loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                    : null,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 40,
                            );
                          },
                        ),
                      ),
                      title: Text('플랫폼: ${media.platform}'),
                      subtitle: Text('미디어 종류: ${media.mediaType}'),
                      trailing: _buildTrailingWidget(media),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrailingWidget(MediaInfo media) {
    final progress = _downloadProgress[media.id];

    if (progress == null) {
      // 다운로드 시작 전
      return IconButton(
        icon: const Icon(Icons.download_for_offline_outlined),
        onPressed: () => _downloadMediaItem(media),
        tooltip: '다운로드',
      );
    } else if (progress >= 0 && progress < 1.0) {
      // 다운로드 중
      return SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          value: progress == 0.0 ? null : progress, // 0%일 때는 indeterminate
          strokeWidth: 3.0,
        ),
      );
    } else if (progress == 1.0) {
      // 다운로드 완료
      return const Icon(Icons.check_circle, color: Colors.green);
    } else {
      // 다운로드 실패
      return IconButton(
        icon: const Icon(Icons.error, color: Colors.red),
        onPressed: () => _downloadMediaItem(media), // 재시도
        tooltip: '재시도',
      );
    }
  }
}
