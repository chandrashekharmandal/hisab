package dev.hisab.hisab.sms

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

/**
 * App-private SQLite queue of captured bank SMS, filled by [SmsReceiver] (even
 * while Flutter isn't running) and by inbox backfill. Dart drains it over
 * the `hisab/sms` channel; draining deletes the rows. The database lives in
 * the app's private data directory and is excluded from backups.
 */
class SmsQueue private constructor(context: Context) :
    SQLiteOpenHelper(context.applicationContext, DB_NAME, null, DB_VERSION) {

    data class Item(val sender: String, val body: String, val receivedAtMillis: Long)

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE queue (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sender TEXT NOT NULL,
                body TEXT NOT NULL,
                received_at INTEGER NOT NULL,
                UNIQUE (sender, body, received_at)
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Single version so far.
    }

    /** Returns true if inserted, false if the same message was already queued. */
    fun add(item: Item): Boolean {
        val values = ContentValues().apply {
            put("sender", item.sender)
            put("body", item.body)
            put("received_at", item.receivedAtMillis)
        }
        val added = writableDatabase.insertWithOnConflict(
            "queue", null, values, SQLiteDatabase.CONFLICT_IGNORE
        ) != -1L
        if (added) onAdded?.invoke()
        return added
    }

    /** Returns every queued item and deletes them in one transaction. */
    @Synchronized
    fun drain(): List<Item> {
        val db = writableDatabase
        val items = mutableListOf<Item>()
        db.beginTransaction()
        try {
            db.query("queue", arrayOf("sender", "body", "received_at"), null, null, null, null, "id ASC")
                .use { c ->
                    while (c.moveToNext()) {
                        items += Item(c.getString(0), c.getString(1), c.getLong(2))
                    }
                }
            db.delete("queue", null, null)
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return items
    }

    companion object {
        private const val DB_NAME = "hisab_sms_queue.db"
        private const val DB_VERSION = 1

        /** Called (on any thread) when a message is queued, so an open app can update at once. */
        @Volatile
        var onAdded: (() -> Unit)? = null

        @Volatile
        private var instance: SmsQueue? = null

        fun get(context: Context): SmsQueue =
            instance ?: synchronized(this) {
                instance ?: SmsQueue(context).also { instance = it }
            }
    }
}
