package com.example.solace

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts Flutter, plus one native helper: saving a data export through the
 * system "Save to" picker (Storage Access Framework). The user chooses
 * where the file goes; no storage permission is needed and nothing passes
 * through the clipboard.
 */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveText") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("busy", "A save is already in progress.", null)
                    return@setMethodCallHandler
                }
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = call.argument<String>("mimeType") ?: "application/json"
                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("fileName") ?: "solace-export.json")
                }
                pendingResult = result
                pendingBytes = (call.argument<String>("text") ?: "").toByteArray(Charsets.UTF_8)
                try {
                    startActivityForResult(intent, SAVE_REQUEST)
                } catch (e: Exception) {
                    pendingResult = null
                    pendingBytes = null
                    result.error("unavailable", "No app is available to save files.", null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAVE_REQUEST) return
        val result = pendingResult ?: return
        val bytes = pendingBytes
        pendingResult = null
        pendingBytes = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            result.success(false) // the user closed the picker
            return
        }
        Thread {
            try {
                val stream = contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("No output stream")
                stream.use { it.write(bytes) }
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread { result.error("write_failed", "Couldn't write the file.", null) }
            }
        }.start()
    }

    companion object {
        private const val CHANNEL = "solace/export"
        private const val SAVE_REQUEST = 4207
    }
}
