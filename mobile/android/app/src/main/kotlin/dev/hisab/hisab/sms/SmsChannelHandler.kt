package dev.hisab.hisab.sms

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * `hisab/sms` MethodChannel:
 * - `hasPermission` → Boolean (RECEIVE_SMS and READ_SMS granted)
 * - `requestPermission` → Boolean
 * - `drainQueue` → List<Map{sender, body, receivedAtMillis}>, deleting them
 * - `backfill({fromMillis})` → Int, inbox messages since then that pass
 *   [SmsFilter] and were newly queued (user-triggered only)
 */
class SmsChannelHandler(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pendingPermission: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
        // Tell Dart as soon as the receiver / notification listener queues something.
        SmsQueue.onAdded = { main.post { channel.invokeMethod("queued", null) } }
    }

    fun dispose() {
        SmsQueue.onAdded = null
        channel.setMethodCallHandler(null)
        io.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> result.success(hasPermission())
            "hasNotificationAccess" -> result.success(hasNotificationAccess())
            "openNotificationAccess" -> {
                activity.startActivity(
                    android.content.Intent(android.provider.Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                result.success(true)
            }
            "requestPermission" -> requestPermission(result)
            "drainQueue" -> runIo(result) {
                SmsQueue.get(activity).drain().map {
                    mapOf(
                        "sender" to it.sender,
                        "body" to it.body,
                        "receivedAtMillis" to it.receivedAtMillis,
                    )
                }
            }
            "backfill" -> {
                if (!hasPermission()) {
                    result.error("PERMISSION_DENIED", "SMS permission not granted", null)
                    return
                }
                val from = (call.argument<Number>("fromMillis"))?.toLong() ?: 0L
                runIo(result) { backfill(from) }
            }
            else -> result.notImplemented()
        }
    }

    private fun hasNotificationAccess(): Boolean {
        val enabled = android.provider.Settings.Secure.getString(
            activity.contentResolver, "enabled_notification_listeners"
        ) ?: return false
        val me = android.content.ComponentName(activity, PaymentNotificationListener::class.java)
        return enabled.split(':').any {
            android.content.ComponentName.unflattenFromString(it) == me
        }
    }

    private fun hasPermission(): Boolean = PERMISSIONS.all {
        activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasPermission()) {
            result.success(true)
            return
        }
        if (pendingPermission != null) {
            result.error("IN_PROGRESS", "A permission request is already showing", null)
            return
        }
        pendingPermission = result
        activity.requestPermissions(PERMISSIONS, REQUEST_CODE)
    }

    /** Forwarded from MainActivity.onRequestPermissionsResult. */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        pendingPermission?.success(hasPermission())
        pendingPermission = null
        return true
    }

    private fun backfill(fromMillis: Long): Int {
        val queue = SmsQueue.get(activity)
        var added = 0
        activity.contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE),
            "${Telephony.Sms.DATE} >= ?",
            arrayOf(fromMillis.toString()),
            "${Telephony.Sms.DATE} ASC",
        )?.use { c ->
            while (c.moveToNext()) {
                val sender = c.getString(0)
                val body = c.getString(1)
                val date = c.getLong(2)
                if (SmsFilter.accept(sender, body) &&
                    queue.add(SmsQueue.Item(sender, body, date))
                ) {
                    added++
                }
            }
        }
        return added
    }

    private fun <T> runIo(result: MethodChannel.Result, block: () -> T) {
        io.execute {
            try {
                val value = block()
                main.post { result.success(value) }
            } catch (e: SecurityException) {
                main.post { result.error("PERMISSION_DENIED", "SMS permission not granted", null) }
            } catch (e: Exception) {
                // The message never includes SMS content.
                main.post { result.error("SMS_ERROR", e.javaClass.simpleName, null) }
            }
        }
    }

    companion object {
        const val CHANNEL = "hisab/sms"
        private const val REQUEST_CODE = 4711
        private val PERMISSIONS = arrayOf(
            Manifest.permission.RECEIVE_SMS,
            Manifest.permission.READ_SMS,
        )
    }
}
