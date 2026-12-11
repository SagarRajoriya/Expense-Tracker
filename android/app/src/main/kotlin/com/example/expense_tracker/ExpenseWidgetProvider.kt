package com.example.expense_tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Home screen widget that shows the total amount spent and a "+" button that
 * opens the app directly on the Add Expense screen.
 *
 * Data is pushed from Flutter (see MainActivity's "updateWidget" call) and
 * stored in SharedPreferences so the widget can render even when the app is
 * not running.
 */
class ExpenseWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val views = buildViews(context)
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        private const val PREFS_NAME = "expense_widget_prefs"
        private const val KEY_TOTAL = "total"
        private const val KEY_COUNT = "count"
        private const val DEFAULT_TOTAL = "₹0.00"

        const val EXTRA_ACTION = "widget_action"
        const val ACTION_ADD_EXPENSE = "add_expense"

        fun saveData(context: Context, total: String, count: Int) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_TOTAL, total)
                .putInt(KEY_COUNT, count)
                .apply()
        }

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, ExpenseWidgetProvider::class.java)
            )
            if (ids.isEmpty()) return
            manager.updateAppWidget(ids, buildViews(context))
        }

        private fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val total = prefs.getString(KEY_TOTAL, DEFAULT_TOTAL) ?: DEFAULT_TOTAL
            val count = prefs.getInt(KEY_COUNT, 0)

            val views = RemoteViews(context.packageName, R.layout.expense_widget)
            views.setTextViewText(R.id.widget_total, total)
            views.setTextViewText(
                R.id.widget_count,
                if (count == 1) "1 expense" else "$count expenses"
            )

            // Tapping the widget body opens the app.
            views.setOnClickPendingIntent(
                R.id.widget_root,
                launchAppIntent(context, null, 0)
            )
            // Tapping "+" opens the app on the Add Expense screen.
            views.setOnClickPendingIntent(
                R.id.widget_add_button,
                launchAppIntent(context, ACTION_ADD_EXPENSE, 1)
            )
            return views
        }

        private fun launchAppIntent(
            context: Context,
            action: String?,
            requestCode: Int
        ): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                if (action != null) putExtra(EXTRA_ACTION, action)
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
