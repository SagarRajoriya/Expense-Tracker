package com.example.expense_tracker

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Locale

/**
 * Shows the "Add this expense?" notification. Tapping it opens the app on the
 * Add Expense screen with only the amount filled in.
 */
object SmsExpenseNotifier {
    const val EXTRA_AMOUNT = "sms_amount"
    const val ACTION_ADD_FROM_SMS = "add_expense_from_sms"

    private const val CHANNEL_ID = "sms_expense_suggestions"

    fun show(context: Context, amount: Double) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // Covers both the Android 13+ runtime permission and the user turning
        // notifications off in system settings.
        if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return

        ensureChannel(context, manager)

        val amountText = String.format(Locale.US, "%.2f", amount)
        val notificationId = (System.currentTimeMillis() % Int.MAX_VALUE).toInt()

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(ExpenseWidgetProvider.EXTRA_ACTION, ACTION_ADD_FROM_SMS)
            putExtra(EXTRA_AMOUNT, amountText)
        }
        // A unique request code per notification keeps each one's amount.
        val contentIntent = PendingIntent.getActivity(
            context,
            notificationId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
        }

        val notification = builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(context.getString(R.string.sms_notification_title))
            .setContentText(
                context.getString(R.string.sms_notification_text, "₹$amountText")
            )
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_RECOMMENDATION)
            .build()

        manager.notify(notificationId, notification)
    }

    private fun ensureChannel(context: Context, manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < 26) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.sms_channel_name),
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = context.getString(R.string.sms_channel_description)
        }
        manager.createNotificationChannel(channel)
    }
}
