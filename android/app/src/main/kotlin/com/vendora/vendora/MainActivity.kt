package com.vendora.vendora

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vendora/files").setMethodCallHandler { call, result ->
            if (call.method != "saveDownload") return@setMethodCallHandler result.notImplemented()
            // the Downloads collection needs no permission, but only exists from Android 10
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                return@setMethodCallHandler result.error("unsupported", "Downloading needs Android 10 or newer", null)
            }
            try {
                val mime = call.argument<String>("mime")!!
                open(save(call.argument<String>("name")!!, call.argument<ByteArray>("bytes")!!, mime), mime)
                result.success(null)
            } catch (e: Exception) {
                result.error("save_failed", e.message, null)
            }
        }
    }

    private fun save(name: String, bytes: ByteArray, mime: String): Uri {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, mime)
            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)!!
        contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
        return uri
    }

    // shows the file if the phone has a viewer; it is saved either way
    private fun open(uri: Uri, mime: String) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        } catch (_: android.content.ActivityNotFoundException) {
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        preferHighestRefreshRate()
        createNotificationChannel()
    }

    // "high" so a push drops down from the top instead of only sitting in the tray
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel("vendora", "Orders and offers", NotificationManager.IMPORTANCE_HIGH)
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    // some phones (e.g. MIUI) keep apps at 60Hz unless they ask for more
    @Suppress("DEPRECATION")
    private fun preferHighestRefreshRate() {
        val screen = windowManager.defaultDisplay
        val current = screen.mode
        val best = screen.supportedModes
            .filter { it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight }
            .maxByOrNull { it.refreshRate } ?: return
        window.attributes = window.attributes.apply { preferredDisplayModeId = best.modeId }
    }
}
