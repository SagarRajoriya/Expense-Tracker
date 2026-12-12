package com.example.expense_tracker

/**
 * Extracts the amount from bank / UPI / card *debit* alert SMS messages.
 *
 * Deliberately conservative: it returns null for OTPs, credits, refunds,
 * failed or upcoming transactions, and promotional messages. Only the amount
 * is ever read; nothing else from the message is stored or forwarded.
 */
object SmsParser {

    // "Rs 500", "Rs.1,200.50", "INR 500", "₹500". ₹ is the rupee sign.
    private val AMOUNT_REGEX = Regex(
        """(?:\b(?:rs\.?|inr)|₹)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)""",
        RegexOption.IGNORE_CASE
    )

    // Some banks omit the currency: "debited by 500.0".
    private val AMOUNT_AFTER_DEBIT_REGEX = Regex(
        """\b(?:debited|spent|paid|withdrawn)\s+(?:by|for|of|with)\s+(?:rs\.?|inr|₹)?\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)""",
        RegexOption.IGNORE_CASE
    )

    private val DEBIT_REGEX = Regex(
        """\b(?:debited|spent|paid|withdrawn|purchase|purchased|sent)\b""",
        RegexOption.IGNORE_CASE
    )

    private val CREDIT_REGEX = Regex(
        """\b(?:credited|received|refund(?:ed)?|reversed|reversal|cashback|deposited)\b""",
        RegexOption.IGNORE_CASE
    )

    // Messages that mention money but are not completed spending.
    private val IGNORE_REGEX = Regex(
        """\b(?:otp|one[- ]time password|verification code|will be|would be|is due|due on|due by|failed|declined|unsuccessful|insufficient|requested|pre-?approved|offer|apply now|congratulations)\b""",
        RegexOption.IGNORE_CASE
    )

    // An amount right after one of these is a balance, not the transaction.
    private val BALANCE_WORDS = Regex("""bal|limit|avl|available|outstanding""", RegexOption.IGNORE_CASE)

    /** Returns the debited amount, or null if [message] is not a debit alert. */
    fun parseDebitAmount(message: String): Double? {
        val text = message.trim()
        if (text.isEmpty() || IGNORE_REGEX.containsMatchIn(text)) return null

        // The first direction word decides: "debited ... credited to X" is a
        // debit, "credited ... debited" is not.
        val debitIndex = DEBIT_REGEX.find(text)?.range?.first ?: return null
        val creditIndex = CREDIT_REGEX.find(text)?.range?.first
        if (creditIndex != null && creditIndex < debitIndex) return null

        for (match in AMOUNT_REGEX.findAll(text)) {
            val start = match.range.first
            // Look at the few characters before the amount, but only within
            // the same sentence, so "Avl Bal Rs 9000. Rs 500 debited" works.
            val before = text.substring(maxOf(0, start - 20), start)
                .substringAfterLast(". ")
                .substringAfterLast(';')
                .substringAfterLast('\n')
            if (BALANCE_WORDS.containsMatchIn(before)) continue
            toAmount(match.groupValues[1])?.let { return it }
        }

        val fallback = AMOUNT_AFTER_DEBIT_REGEX.find(text)
        if (fallback != null) {
            toAmount(fallback.groupValues[1])?.let { return it }
        }
        return null
    }

    private fun toAmount(raw: String): Double? {
        val value = raw.replace(",", "").toDoubleOrNull() ?: return null
        return if (value > 0 && value < 100_000_000) value else null
    }
}
