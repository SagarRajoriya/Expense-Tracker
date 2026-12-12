package com.example.expense_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

/**
 * Listens for incoming SMS (works even when the app is closed). If the
 * message looks like a bank / UPI / card debit alert, it posts a notification
 * asking whether to add it as an expense.
 *
 * Privacy: the message text is parsed in memory only to find the amount. It is
 * never logged, stored or sent anywhere.
 */
class SmsReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        if (!SmsSettings.isEnabled(context)) return

        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return

        // Long messages arrive in several parts; join them per sender.
        val bodiesBySender = LinkedHashMap<String, StringBuilder>()
        for (message in messages) {
            val sender = message.originatingAddress ?: continue
            bodiesBySender.getOrPut(sender) { StringBuilder() }
                .append(message.messageBody ?: "")
        }

        for ((sender, body) in bodiesBySender) {
            // Banks and payment apps use alphanumeric sender IDs (e.g.
            // "AX-HDFCBK"). Plain phone numbers are people, so skip them.
            if (sender.none { it.isLetter() }) continue

            val amount = SmsParser.parseDebitAmount(body.toString()) ?: continue
            SmsExpenseNotifier.show(context, amount)
        }
    }
}
