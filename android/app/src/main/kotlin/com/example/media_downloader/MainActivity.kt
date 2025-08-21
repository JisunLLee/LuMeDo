package com.example.media_downloader

import android.content.ContentValues
import android.os.Build
import android.provider.MediaStore
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException

class MainActivity: FlutterActivity() {
    // Dart 코드에서 정의한 채널 이름과 동일해야 합니다.
    private val CHANNEL = "com.example.media_downloader/gallery"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler {
            // Flutter에서 메서드를 호출하면 이 블록이 실행됩니다.
            call, result ->
            if (call.method == "saveToGallery") {
                val path = call.argument<String>("path")
                if (path == null) {
                    result.error("INVALID_ARGUMENT", "File path cannot be null.", null)
                } else {
                   try {
                       val success = saveFileToGallery(path)
                       result.success(success)
                   } catch (e: IOException) {
                       result.error("SAVE_FAILED", "Failed to save file to gallery.", e.message)
                   }
                }
            } else {
                result.notImplemented()
            }
        }
    }
    
    private fun saveFileToGallery(filePath: String): Boolean {
        val file = File(filePath)
        if (!file.exists()) {
            return false
        }

        val contentValues = ContentValues()
        val fileName = file.name
        val mimeType = getMimeType(fileName)

        contentValues.put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
        contentValues.put(MediaStore.MediaColumns.MIME_TYPE, mimeType)

        // Android Q (API 29) 이상에서는 IS_PENDING을 사용하여 안전하게 파일을 씁니다.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            contentValues.put(MediaStore.MediaColumns.IS_PENDING, 1)
        }

        val resolver = applicationContext.contentResolver
        // 파일의 MIME 타입에 따라 이미지 또는 비디오 컬렉션을 선택합니다.
        val collection = if (mimeType?.startsWith("video") == true) {
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        } else {
            MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        }

        val uri = resolver.insert(collection, contentValues) ?: return false

        try {
            resolver.openOutputStream(uri)?.use { outputStream ->
                FileInputStream(file).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentValues.clear()
                contentValues.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, contentValues, null, null)
            }
            return true
        } catch (e: Exception) {
            // 실패 시, 불완전하게 생성된 미디어 파일을 삭제합니다.
            resolver.delete(uri, null, null)
            throw e
        }
    }

    private fun getMimeType(fileName: String): String? {
        return when (fileName.substringAfterLast('.', "").lowercase()) {
            "jpg", "jpeg" -> "image/jpeg"
            "png" -> "image/png"
            "gif" -> "image/gif"
            "mp4" -> "video/mp4"
            "mov" -> "video/quicktime"
            else -> null // 알 수 없는 타입
        }
    }
}