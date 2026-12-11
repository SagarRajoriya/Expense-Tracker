package com.example.expense_tracker

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter UI and exposes two MethodChannels:
 *  - [CHANNEL]: push the latest total to the home screen widget and tell
 *    Flutter when the app was opened from the widget's "+" button.
 *  - [FILES_CHANNEL]: open the system "save file" / "open file" dialogs
 *    (Storage Access Framework) used for Excel export and import. No storage
 *    permission is required.
 */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    private var pendingAction: String? = null

    // State for an in-flight save/pick dialog.
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingSaveBytes: ByteArray? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Only treat the launch intent as a widget action on a fresh launch,
        // not when the activity is recreated (rotation, theme change, ...).
        if (savedInstanceState == null) {
            pendingAction = intent?.getStringExtra(ExpenseWidgetProvider.EXTRA_ACTION)
        }
        intent?.removeExtra(ExpenseWidgetProvider.EXTRA_ACTION)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    val total = call.argument<String>("total")
                    val count = call.argument<Int>("count") ?: 0
                    if (total == null) {
                        result.error("INVALID_ARGS", "'total' is required", null)
                    } else {
                        ExpenseWidgetProvider.saveData(applicationContext, total, count)
                        ExpenseWidgetProvider.updateAllWidgets(applicationContext)
                        result.success(null)
                    }
                }
                "getInitialAction" -> {
                    val action = pendingAction
                    pendingAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        }
        channel = methodChannel

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFile" -> startSaveFile(
                        call.argument<ByteArray>("bytes"),
                        call.argument<String>("fileName"),
                        call.argument<String>("mimeType"),
                        result
                    )
                    "pickFile" -> startPickFile(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun startSaveFile(
        bytes: ByteArray?,
        fileName: String?,
        mimeType: String?,
        result: MethodChannel.Result
    ) {
        if (bytes == null || fileName == null) {
            result.error("INVALID_ARGS", "'bytes' and 'fileName' are required", null)
            return
        }
        if (pendingFileResult != null) {
            result.error("BUSY", "Another file dialog is already open", null)
            return
        }
        pendingFileResult = result
        pendingSaveBytes = bytes
        val saveIntent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType ?: "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        try {
            startActivityForResult(saveIntent, REQUEST_SAVE_FILE)
        } catch (e: Exception) {
            clearPendingFile()
            result.error("NO_FILE_DIALOG", "Could not open the save dialog: ${e.message}", null)
        }
    }

    private fun startPickFile(result: MethodChannel.Result) {
        if (pendingFileResult != null) {
            result.error("BUSY", "Another file dialog is already open", null)
            return
        }
        pendingFileResult = result
        val pickIntent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    XLSX_MIME,
                    "application/vnd.ms-excel",
                    "application/octet-stream"
                )
            )
        }
        try {
            startActivityForResult(pickIntent, REQUEST_PICK_FILE)
        } catch (e: Exception) {
            clearPendingFile()
            result.error("NO_FILE_DIALOG", "Could not open the file picker: ${e.message}", null)
        }
    }

    private fun clearPendingFile() {
        pendingFileResult = null
        pendingSaveBytes = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_SAVE_FILE && requestCode != REQUEST_PICK_FILE) return

        val result = pendingFileResult
        val bytesToSave = pendingSaveBytes
        clearPendingFile()
        if (result == null) return

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // User cancelled: save -> false, pick -> null.
            result.success(if (requestCode == REQUEST_SAVE_FILE) false else null)
            return
        }

        try {
            if (requestCode == REQUEST_SAVE_FILE) {
                val stream = contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("Cannot open the destination file")
                stream.use { it.write(bytesToSave ?: ByteArray(0)) }
                result.success(true)
            } else {
                val stream = contentResolver.openInputStream(uri)
                    ?: throw IllegalStateException("Cannot open the selected file")
                result.success(stream.use { it.readBytes() })
            }
        } catch (e: Exception) {
            result.error("FILE_IO_FAILED", e.message, null)
        }
    }

    // App is already running (singleTop) and the widget is tapped.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val action = intent.getStringExtra(ExpenseWidgetProvider.EXTRA_ACTION)
        if (action != null) {
            intent.removeExtra(ExpenseWidgetProvider.EXTRA_ACTION)
            channel?.invokeMethod("onWidgetAction", action)
        }
    }

    companion object {
        const val CHANNEL = "com.example.expense_tracker/widget"
        const val FILES_CHANNEL = "com.example.expense_tracker/files"

        private const val REQUEST_SAVE_FILE = 7301
        private const val REQUEST_PICK_FILE = 7302
        private const val XLSX_MIME =
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    }
}
