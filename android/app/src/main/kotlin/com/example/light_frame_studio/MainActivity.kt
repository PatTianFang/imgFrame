package com.example.light_frame_studio

import android.Manifest
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "framestudio/gallery"
        private const val WRITE_STORAGE_REQUEST = 4101
    }

    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveBytes: ByteArray? = null
    private var pendingSaveFileName: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "saveImageToGallery") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val bytes = call.argument<ByteArray>("bytes")
            val fileName = call.argument<String>("fileName")
            if (bytes == null || fileName.isNullOrBlank()) {
                result.error("INVALID_ARGUMENT", "PNG bytes and fileName are required", null)
                return@setMethodCallHandler
            }
            saveImage(bytes, fileName, result)
        }
    }

    private fun saveImage(
        bytes: ByteArray,
        fileName: String,
        result: MethodChannel.Result,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
            checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            if (pendingSaveResult != null) {
                result.error("SAVE_IN_PROGRESS", "Another image is being saved", null)
                return
            }
            pendingSaveResult = result
            pendingSaveBytes = bytes
            pendingSaveFileName = fileName
            requestPermissions(
                arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                WRITE_STORAGE_REQUEST,
            )
            return
        }

        try {
            val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                saveWithMediaStore(bytes, fileName)
            } else {
                saveLegacy(bytes, fileName)
            }
            result.success(uri.toString())
        } catch (error: Exception) {
            result.error("SAVE_FAILED", error.message ?: "Unable to save image", null)
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun saveWithMediaStore(bytes: ByteArray, fileName: String): Uri {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "$fileName.png")
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_PICTURES}/FrameStudio",
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: error("MediaStore did not return an image URI")
        try {
            resolver.openOutputStream(uri)?.use { output ->
                output.write(bytes)
            } ?: error("Unable to open the image output stream")
            val publishedValues = ContentValues().apply {
                put(MediaStore.Images.Media.IS_PENDING, 0)
            }
            resolver.update(uri, publishedValues, null, null)
            return uri
        } catch (error: Exception) {
            resolver.delete(uri, null, null)
            throw error
        }
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(bytes: ByteArray, fileName: String): Uri {
        val pictures = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
        val folder = File(pictures, "FrameStudio")
        if (!folder.exists() && !folder.mkdirs()) {
            error("Unable to create the FrameStudio pictures folder")
        }
        val file = File(folder, "$fileName.png")
        FileOutputStream(file).use { output ->
            output.write(bytes)
        }
        sendBroadcast(Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(file)))
        return Uri.fromFile(file)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != WRITE_STORAGE_REQUEST) return

        val result = pendingSaveResult ?: return
        val bytes = pendingSaveBytes
        val fileName = pendingSaveFileName
        pendingSaveResult = null
        pendingSaveBytes = null
        pendingSaveFileName = null

        if (grantResults.firstOrNull() != PackageManager.PERMISSION_GRANTED) {
            result.error("PERMISSION_DENIED", "Storage permission is required to save images", null)
            return
        }
        if (bytes == null || fileName.isNullOrBlank()) {
            result.error("INVALID_ARGUMENT", "PNG bytes and fileName are required", null)
            return
        }
        try {
            result.success(saveLegacy(bytes, fileName).toString())
        } catch (error: Exception) {
            result.error("SAVE_FAILED", error.message ?: "Unable to save image", null)
        }
    }
}
