package com.example.expense_tracker

import android.content.Context

/**
 * Stores whether the user switched on "Detect expenses from SMS". Kept in
 * SharedPreferences (not Flutter) because [SmsReceiver] runs even when the
 * app is closed.
 */
object SmsSettings {
    private const val PREFS_NAME = "expense_sms_prefs"
    private const val KEY_ENABLED = "enabled"

    fun isEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_ENABLED, false)

    fun setEnabled(context: Context, enabled: Boolean) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ENABLED, enabled)
            .apply()
    }
}
