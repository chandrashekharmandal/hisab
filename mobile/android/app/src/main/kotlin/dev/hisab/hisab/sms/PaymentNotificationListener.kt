package dev.hisab.hisab.sms

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Reads notifications from payment and bank apps (GPay, PhonePe, Paytm,
 * bank apps…) and queues the ones that look like a completed payment, next
 * to captured SMS. Dart parses them when the app opens. Runs without the
 * Flutter engine. Nothing is logged and nothing leaves the phone.
 *
 * Only active after you grant "Notification access" to Hisab in Android
 * settings.
 */
class PaymentNotificationListener : NotificationListenerService() {

    /** Same text reposted (progress updates, re-alerts) within 10 minutes is ignored. */
    private val recent = LinkedHashMap<String, Long>()

    /** Payment notifications still in the tray when access is granted / the service starts. */
    override fun onListenerConnected() {
        try {
            activeNotifications?.forEach { onNotificationPosted(it) }
        } catch (_: SecurityException) {
            // Access was revoked in the meantime.
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val pkg = sbn.packageName ?: return
        val whatsapp = pkg in WHATSAPP
        val mail = pkg in MAIL
        if (pkg !in PAYMENT_APPS && pkg !in SHOPPING_APPS && !whatsapp && !mail) return
        val n = sbn.notification ?: return
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        if (n.flags and Notification.FLAG_ONGOING_EVENT != 0) return
        val extras = n.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val text = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        // Email: only transaction alerts sent by a bank's alert address.
        if (mail && !BANK_ALERT_MAIL.containsMatchIn(title)) return
        if (whatsapp) {
            // Only business chats of banks and shopping/food/travel apps. Personal
            // and group chats are dropped here, in memory, and never stored.
            if (extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION, false)) return
            if (title.contains(':') || !WHATSAPP_BUSINESS.containsMatchIn(title)) return
        }
        val body = listOf(title, text).filter { it.isNotBlank() }.joinToString("\n").trim()
        val keep = if (pkg in SHOPPING_APPS || whatsapp) {
            SmsFilter.looksLikeOrder(body) || SmsFilter.looksFinancial(body)
        } else {
            SmsFilter.looksFinancial(body)
        }
        if (body.isEmpty() || !keep) return

        val now = sbn.postTime.takeIf { it > 0 } ?: System.currentTimeMillis()
        val key = "$pkg\n$body"
        synchronized(recent) {
            recent.entries.removeAll { now - it.value > TEN_MINUTES }
            if (recent.containsKey(key)) return
            recent[key] = now
        }
        SmsQueue.get(this).add(SmsQueue.Item("$SENDER_PREFIX$pkg", body, now))
    }

    companion object {
        const val SENDER_PREFIX = "NOTIF:"
        private const val TEN_MINUTES = 10 * 60 * 1000L

        val WHATSAPP = setOf("com.whatsapp", "com.whatsapp.w4b")

        val MAIL = setOf("com.google.android.gm")

        /** Sender shown on a bank's alert email, e.g. "creditcardalerts@kotak…", "HDFC Bank InstaAlerts". */
        private val BANK_ALERT_MAIL = Regex(
            "(?i)alerts?@|instaalert|(?:hdfc|icici|axis|sbi|kotak|idfc|yes ?bank|indusind|airtel).*(?:alert|bank|card)"
        )

        /** Shopping / food / travel apps: their order and payment notifications
         * tell which app a payment was for. Keep in sync with `appPackages` in Dart. */
        val SHOPPING_APPS = setOf(
            "com.snapmint.customerapp",
            "in.amazon.mShop.android.shopping",
            "com.myntra.android",
            "com.flipkart.android",
            "com.meesho.supply",
            "in.swiggy.android",
            "com.application.zomato",
            "com.ownly.customer",
            "com.zeptoconsumerapp",
            "com.grofers.customerapp",
            "com.firstclub.app",
            "com.ubercab",
            "com.rapido.passenger",
            "com.goibibo",
            "cris.org.in.prs.ima",
            "com.application.zomato.district",
            "com.bt.bms",
        )

        /** WhatsApp chat names that are kept (banks and the apps in `lib/data/apps.dart`). */
        private val WHATSAPP_BUSINESS = Regex(
            "(?i)\\b(?:hdfc|icici|axis|sbi|state bank|kotak|airtel|idfc|yes ?bank|indusind|au small|" +
                "bank of baroda|pnb|canara|federal|union bank|onecard|cred|paytm|phonepe|google pay|" +
                "amazon|flipkart|myntra|meesho|snapmint|swiggy|instamart|zomato|ownly|zepto|blinkit|" +
                "firstclub|uber|rapido|goibibo|irctc|district|pvr|inox|bookmyshow|jio)\\b"
        )

        /** Keep in sync with `NotificationApps` in Dart. Messaging apps are left
         * out on purpose: bank SMS are already captured directly. */
        val PAYMENT_APPS = setOf(
            "com.google.android.apps.nbu.paisa.user", // Google Pay
            "com.phonepe.app",                         // PhonePe
            "net.one97.paytm",                         // Paytm
            "in.org.npci.upiapp",                      // BHIM
            "com.dreamplug.androidapp",                // CRED
            "in.amazon.mShop.android.shopping",        // Amazon Pay
            "com.mobikwik_new",                        // MobiKwik
            "com.freecharge.android",                  // Freecharge
            "money.super.payments",                    // super.money
            "com.naviapp",                             // Navi
            "com.myairtelapp",                         // Airtel Thanks / Payments Bank
            "com.sbi.lotusintouch",                    // SBI YONO
            "com.sbi.SBIFreedomPlus",                  // YONO Lite
            "com.sbi.upi",                             // BHIM SBI Pay
            "com.axis.mobile",                         // Axis Mobile
            "com.axisbank.open",                       // Axis open
            "com.msf.kbank.mobile",                    // Kotak
            "com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge", // Kotak811
            "com.snapwork.hdfc",                       // HDFC Bank
            "com.hdfcbank.payzapp",                    // PayZapp
            "com.csam.icici.bank.imobile",             // ICICI iMobile
            "com.icicibank.pockets",                   // ICICI Pockets
            "com.idfcfirstbank.optimus",               // IDFC FIRST
            "com.yesbank",                             // Yes Bank
            "com.onecard.android",                     // OneCard
            "com.sbicard.SBICard",                     // SBI Card
        )
    }
}
