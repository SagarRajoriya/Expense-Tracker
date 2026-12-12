package com.example.expense_tracker

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter UI and exposes three MethodChannels:
 *  - [CHANNEL]: push the latest total to the home screen widget and tell
 *    Flutter when the app was opened from the widget's "+" button.
 *  - [FILES_CHANNEL]: open the system "save file" / "open file" dialogs
 *    (Storage Access Framework) used for Excel export and import. No storage
 *    permission is required.
 *  - [SMS_CHANNEL]: switch "Detect expenses from SMS" on/off, request the
 *    SMS + notification permissions and report their status.
 */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    // Set when the app is launched from the widget or an SMS notification.
    // Holds {"action": String, "amount": String?}.
    private var pendingLaunch: Map<String, Any?>? = null

    private var pendingPermissionResult: MethodChannel.Result? = null

    // State for an in-flight save/pick dialog.
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingSaveBytes: ByteArray? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Only treat the launch intent as an action on a fresh launch, not
        // when the activity is recreated (rotation, theme change, ...).
        val launch = extractLaunch(intent)
        if (savedInstanceState == null) {
            pendingLaunch = launch
        }
    }

    /** Reads (and removes) the widget / SMS-notification action from [intent]. */
    private fun extractLaunch(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val action = intent.getStringExtra(ExpenseWidgetProvider.EXTRA_ACTION) ?: return null
        val launch = HashMap<String, Any?>()
        launch["action"] = action
        intent.getStringExtra(SmsExpenseNotifier.EXTRA_AMOUNT)?.let { launch["amount"] = it }
        intent.removeExtra(ExpenseWidgetProvider.EXTRA_ACTION)
        intent.removeExtra(SmsExpenseNotifier.EXTRA_AMOUNT)
        return launch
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
                    val launch = pendingLaunch
                    pendingLaunch = null
                    result.success(launch)
                }
                else -> result.notImplemented()
            }
        }
        channel = methodChannel

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> result.success(smsStatus())
                    "enable" -> enableSmsDetection(result)
                    "disable" -> {
                        SmsSettings.setEnabled(applicationContext, false)
                        result.success(smsStatus())
                    }
                    "sendTestNotification" -> {
                        SmsExpenseNotifier.show(applicationContext, 250.0)
                        result.success(null)
                    }
                    "openAppSettings" -> {
                        val settingsIntent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(settingsIntent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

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

    // ------------------------------------------------------------ SMS setup

    private fun hasPermission(permission: String): Boolean =
        Build.VERSION.SDK_INT < 23 ||
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun notificationsAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < 24) return true
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return manager.areNotificationsEnabled()
    }

    private fun smsStatus(): Map<String, Any> {
        val smsGranted = hasPermission(Manifest.permission.RECEIVE_SMS)
        val notificationsGranted = notificationsAllowed()
        return mapOf(
            "enabled" to (SmsSettings.isEnabled(applicationContext) && smsGranted && notificationsGranted),
            "smsGranted" to smsGranted,
            "notificationsGranted" to notificationsGranted
        )
    }

    private fun enableSmsDetection(result: MethodChannel.Result) {
        if (pendingPermissionResult != null) {
            result.error("BUSY", "A permission request is already in progress", null)
            return
        }
        if (Build.VERSION.SDK_INT < 23) {
            finishEnable(result)
            return
        }
        val needed = ArrayList<String>()
        if (!hasPermission(Manifest.permission.RECEIVE_SMS)) {
            needed.add(Manifest.permission.RECEIVE_SMS)
        }
        if (Build.VERSION.SDK_INT >= 33 && !hasPermission(Manifest.permission.POST_NOTIFICATIONS)) {
            needed.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (needed.isEmpty()) {
            finishEnable(result)
            return
        }
        pendingPermissionResult = result
        requestPermissions(needed.toTypedArray(), REQUEST_SMS_PERMISSIONS)
    }

    private fun finishEnable(result: MethodChannel.Result) {
        val allGranted = hasPermission(Manifest.permission.RECEIVE_SMS) && notificationsAllowed()
        SmsSettings.setEnabled(applicationContext, allGranted)
        result.success(smsStatus())
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_SMS_PERMISSIONS) return
        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        finishEnable(result)
    }

    // -------------------------------------------------------- file dialogs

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
        val launch = extractLaunch(intent)
        if (launch != null) {
            channel?.invokeMethod("onWidgetAction", launch)
        }
    }

    companion object {
        const val CHANNEL = "com.example.expense_tracker/widget"
        const val FILES_CHANNEL = "com.example.expense_tracker/files"
        const val SMS_CHANNEL = "com.example.expense_tracker/sms"

        private const val REQUEST_SMS_PERMISSIONS = 7303

        private const val REQUEST_SAVE_FILE = 7301
        private const val REQUEST_PICK_FILE = 7302
        private const val XLSX_MIME =
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    }
}
