package com.gutzz.companion

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import org.json.JSONObject
import java.util.Locale

/**
 * Reads new message notifications from WhatsApp and Instagram, and sends a
 * reply through the notification's own Reply action.
 *
 * Nothing is sent without the user's yes in the app. Only the contacts the
 * user picked are watched.
 */
class BuffyNotifications : NotificationListenerService() {
    companion object {
        private const val TAG = "BuffyNotify"
        private const val PREFS = "buffy_messages"
        private const val KEY_LAST_KEY = "last_key"
        private const val KEY_LAST_TEXT = "last_text"
        private const val KEY_PENDING = "pending"
        private const val WATCH = "watch_contacts"

        private val appPackages = mapOf(
            "com.whatsapp" to "WhatsApp",
            "com.whatsapp.w4b" to "WhatsApp Business",
            "com.instagram.android" to "Instagram",
        )

        @Volatile
        private var instance: BuffyNotifications? = null

        /** True when the user allowed notification access for Buffy. */
        fun hasAccess(context: Context): Boolean {
            val flat = try {
                Settings.Secure.getString(
                    context.contentResolver,
                    "enabled_notification_listeners"
                )
            } catch (_: Exception) {
                null
            } ?: return false
            val us = ComponentName(context, BuffyNotifications::class.java)
            return flat.split(":").any {
                it.equals(us.flattenToString(), true) ||
                    it.startsWith("${context.packageName}/", true)
            }
        }

        fun openSettings(context: Context) {
            try {
                context.startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
                try {
                    context.startActivity(
                        Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                } catch (_: Exception) {
                }
            }
        }

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        /** The contacts the user allows Buffy to watch, lower case. */
        fun watchedContacts(context: Context): List<String> =
            prefs(context).getString(WATCH, "")
                ?.split(',')
                ?.map { it.trim().lowercase(Locale.US) }
                ?.filter { it.isNotEmpty() }
                ?: emptyList()

        fun setWatchedContacts(context: Context, names: String) {
            prefs(context).edit().putString(WATCH, names).apply()
            Log.i(TAG, "watching contacts: $names")
        }

        /** A message that arrived while the app was closed, or null. */
        fun consumePending(context: Context): Map<String, Any?>? {
            val p = prefs(context)
            val raw = p.getString(KEY_PENDING, null) ?: return null
            p.edit().remove(KEY_PENDING).apply()
            return try {
                val json = JSONObject(raw)
                mapOf(
                    "sender" to json.optString("sender"),
                    "text" to json.optString("text"),
                    "app" to json.optString("app"),
                )
            } catch (_: Exception) {
                null
            }
        }

        private fun senderIsWatched(context: Context, sender: String): Boolean {
            val watched = watchedContacts(context)
            if (watched.isEmpty()) return false
            val low = sender.lowercase(Locale.US)
            return watched.any { low.contains(it) || it.contains(low) }
        }

        /**
         * Sends [body] to [sender] on [app] with the notification Reply
         * action. Returns true when the message was handed to the app.
         */
        fun reply(context: Context, app: String, sender: String, body: String): Boolean {
            val service = instance
            if (service == null) {
                Log.w(TAG, "reply failed: no notification service")
                return false
            }
            val packageName = appPackages.entries
                .firstOrNull { it.value.equals(app, true) || it.key == app }
                ?.key
                ?: appPackages.entries.firstOrNull {
                    it.value.lowercase(Locale.US).contains(app.lowercase(Locale.US))
                }?.key
                ?: return false
            val active = try {
                service.activeNotifications
            } catch (_: Exception) {
                null
            } ?: return false
            for (sbn in active) {
                if (sbn.packageName != packageName) continue
                val n = sbn.notification ?: continue
                val title = n.extras?.getCharSequence(Notification.EXTRA_TITLE)
                    ?.toString()?.trim().orEmpty()
                if (title.isEmpty()) continue
                if (!title.lowercase(Locale.US)
                        .contains(sender.lowercase(Locale.US))
                ) continue
                val action = n.actions?.firstOrNull {
                    it.remoteInputs?.isNotEmpty() == true
                } ?: continue
                val inputs = action.remoteInputs ?: continue
                val intent = Intent()
                val bundle = Bundle()
                for (input in inputs) {
                    bundle.putCharSequence(input.resultKey, body)
                }
                android.app.RemoteInput.addResultsToIntent(inputs, intent, bundle)
                return try {
                    action.actionIntent.send(context, 0, intent)
                    Log.i(TAG, "reply sent to $title via $packageName")
                    true
                } catch (e: Exception) {
                    Log.w(TAG, "reply failed: $e")
                    false
                }
            }
            Log.w(TAG, "reply failed: no notification from $sender on $packageName")
            return false
        }
    }

    override fun onListenerConnected() {
        instance = this
        Log.i(TAG, "notification listener connected")
    }

    override fun onListenerDisconnected() {
        if (instance === this) instance = null
        Log.i(TAG, "notification listener disconnected")
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val sbn = sbn ?: return
        val app = appPackages[sbn.packageName] ?: return
        val n = sbn.notification ?: return
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        if (n.flags and Notification.FLAG_ONGOING_EVENT != 0) return
        val extras = n.extras ?: return
        val sender = extras.getCharSequence(Notification.EXTRA_TITLE)
            ?.toString()?.trim().orEmpty()
        var text = extras.getCharSequence(Notification.EXTRA_TEXT)
            ?.toString()?.trim().orEmpty()
        if (text.isEmpty()) {
            val big = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?.toString()?.trim().orEmpty()
            if (big.isNotEmpty()) text = big
        }
        if (sender.isEmpty() || text.isEmpty()) return
        // Skip "2 new messages" style summaries and media notices.
        if (text.matches(Regex("^\\d+ new messages?$"))) return
        if (!senderIsWatched(this, sender)) return

        val key = sbn.key ?: ""
        val p = prefs(this)
        if (p.getString(KEY_LAST_KEY, null) == key &&
            p.getString(KEY_LAST_TEXT, null) == text
        ) return
        p.edit()
            .putString(KEY_LAST_KEY, key)
            .putString(KEY_LAST_TEXT, text)
            .apply()

        Log.i(TAG, "message from $sender on $app: $text")
        val delivered = MainActivity.deliverMessage(sender, text, app)
        if (!delivered) {
            val json = JSONObject()
                .put("sender", sender)
                .put("text", text)
                .put("app", app)
            p.edit().putString(KEY_PENDING, json.toString()).apply()
        }
    }
}
