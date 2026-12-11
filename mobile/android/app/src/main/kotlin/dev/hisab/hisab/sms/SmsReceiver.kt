package dev.hisab.hisab.sms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

/**
 * Manifest-declared receiver for `SMS_RECEIVED`. Runs without the Flutter
 * engine, so capture works while the app is closed. Messages that aren't
 * from an allow-listed bank, don't look like a completed transaction or are
 * OTPs are dropped immediately. Nothing about the SMS is ever logged.
 */
class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        if (parts.isEmpty()) return

        // A long SMS arrives as several parts from the same sender.
        val bySender = linkedMapOf<String, StringBuilder>()
        var receivedAt = System.currentTimeMillis()
        for (part in parts) {
            val sender = part.displayOriginatingAddress ?: part.originatingAddress ?: continue
            bySender.getOrPut(sender) { StringBuilder() }.append(part.displayMessageBody ?: "")
            if (part.timestampMillis > 0) receivedAt = part.timestampMillis
        }

        val queue = SmsQueue.get(context)
        for ((sender, body) in bySender) {
            val text = body.toString()
            if (SmsFilter.accept(sender, text)) {
                queue.add(SmsQueue.Item(sender, text, receivedAt))
            }
        }
    }
}
