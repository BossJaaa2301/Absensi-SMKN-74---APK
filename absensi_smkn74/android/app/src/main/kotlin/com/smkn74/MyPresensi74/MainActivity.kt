package com.smkn74.MyPresensi74

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DOWNLOAD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method != "savePdfToDownloads") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val bytes = call.argument<ByteArray>("bytes")
            val requestedName = call.argument<String>("fileName")
            if (bytes == null || requestedName.isNullOrBlank()) {
                result.error("INVALID_PDF", "PDF data or filename is missing.", null)
                return@setMethodCallHandler
            }

            val fileName = requestedName
                .substringAfterLast('/')
                .substringAfterLast('\\')
                .ifBlank { "attendance_report.pdf" }

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val values = ContentValues().apply {
                        put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                        put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                        put(
                            MediaStore.Downloads.RELATIVE_PATH,
                            Environment.DIRECTORY_DOWNLOADS,
                        )
                        put(MediaStore.Downloads.IS_PENDING, 1)
                    }
                    val uri = contentResolver.insert(
                        MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                        values,
                    ) ?: throw IOException("Could not create PDF in Downloads.")

                    try {
                        contentResolver.openOutputStream(uri)?.use { output ->
                            output.write(bytes)
                        } ?: throw IOException("Could not open the PDF output stream.")
                        contentResolver.update(
                            uri,
                            ContentValues().apply {
                                put(MediaStore.Downloads.IS_PENDING, 0)
                            },
                            null,
                            null,
                        )
                        result.success(uri.toString())
                    } catch (error: Exception) {
                        contentResolver.delete(uri, null, null)
                        throw error
                    }
                } else {
                    val downloads = File(
                        getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS),
                        "",
                    )
                    if (!downloads.exists() && !downloads.mkdirs()) {
                        throw IOException("Could not create the Downloads directory.")
                    }
                    val file = File(downloads, fileName)
                    file.writeBytes(bytes)
                    result.success(file.absolutePath)
                }
            } catch (error: Exception) {
                result.error("PDF_SAVE_FAILED", error.message, null)
            }
        }
    }

    private companion object {
        const val DOWNLOAD_CHANNEL = "com.smkn74.MyPresensi74/pdf_downloads"
    }
}
