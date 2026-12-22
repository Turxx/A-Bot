package com.gutzz.companion

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.AlarmClock
import android.provider.ContactsContract
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.min

/**
 * The small Kotlin side: opens apps, runs app searches and video links with
 * official intents, calls and messages contacts, sets alarms, and controls
 * the mascot / wake word service.
 * No accessibility service, no screen scraping.
 */
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "companion/platform"
    private var channel: MethodChannel? = null
    private var flutterReady = false
    private var pendingMicResult: MethodChannel.Result? = null
    private var pendingContactsResult: MethodChannel.Result? = null

    companion object {
        private const val REQ_MIC = 4101
        private const val REQ_CONTACTS = 4102

        @Volatile
        var pendingCommand: String? = null

        @Volatile
        private var current: MainActivity? = null

        /** Hands a voice command to the running app, or returns false. */
        fun deliverToFlutter(text: String): Boolean {
            val activity = current ?: return false
            return activity.sendEvent("onCommand", text)
        }

        /** Shows the in-app mascot asking "What do you want?". */
        fun deliverAsk(): Boolean = current?.sendEvent("onAsk", null) == true

        /** The command was heard, or the question is over. */
        fun deliverAskDone(): Boolean = current?.sendEvent("onAskDone", null) == true

        /** Hides the in-app mascot after the hide word. */
        fun deliverHide(): Boolean = current?.sendEvent("onHide", null) == true

        /** Hands a new message notification to the app. */
        fun deliverMessage(sender: String, text: String, app: String): Boolean {
            val activity = current ?: return false
            return activity.sendMessageEvent(sender, text, app)
        }
    }

    private fun sendMessageEvent(sender: String, text: String, app: String): Boolean {
        val ch = channel
        if (!flutterReady || ch == null) return false
        ch.invokeMethod(
            "onMessage",
            mapOf("sender" to sender, "text" to text, "app" to app)
        )
        return true
    }

    private fun sendEvent(method: String, text: String?): Boolean {
        val ch = channel
        if (!flutterReady || ch == null) return false
        if (method == "onCommand") {
            val payload: Map<String, Any?> = mapOf("text" to (text ?: ""))
            ch.invokeMethod(method, payload)
        } else {
            ch.invokeMethod(method, null)
        }
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> {
                    flutterReady = true
                    result.success(true)
                }
                "consumeCommand" -> {
                    val text = pendingCommand
                    pendingCommand = null
                    result.success(text)
                }
                "openApp" -> {
                    val name = call.argument<String>("name") ?: ""
                    result.success(openApp(name))
                }
                "dial" -> {
                    val number = call.argument<String>("number") ?: ""
                    result.success(dial(number))
                }
                "hasContactsPermission" -> {
                    result.success(hasContacts())
                }
                "requestContactsPermissions" -> {
                    requestContactsPermission(result)
                }
                "callContact" -> {
                    val name = call.argument<String>("name") ?: ""
                    result.success(callContact(name))
                }
                "sendMessage" -> {
                    val name = call.argument<String>("name") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    val app = call.argument<String>("app") ?: ""
                    result.success(sendMessage(name, body, app))
                }
                "setAlarm" -> {
                    val hour = (call.argument<Any>("hour") as? Number)?.toInt() ?: -1
                    val minute = (call.argument<Any>("minute") as? Number)?.toInt() ?: -1
                    val label = call.argument<String>("label") ?: ""
                    result.success(setAlarm(hour, minute, label))
                }
                "searchInApp" -> {
                    val query = call.argument<String>("query") ?: ""
                    val app = call.argument<String>("app") ?: ""
                    result.success(searchInApp(query, app))
                }
                "playYouTube" -> {
                    val videoId = call.argument<String>("videoId") ?: ""
                    result.success(playYouTube(videoId))
                }
                "hasOverlayPermission" -> {
                    result.success(Settings.canDrawOverlays(this))
                }
                "openOverlaySettings" -> {
                    openOverlaySettings()
                    result.success(true)
                }
                "requestMicPermission" -> requestMicPermission(result)
                "applyFlags" -> {
                    val overlay = call.argument<Boolean>("overlay") ?: false
                    val wake = call.argument<Boolean>("wake") ?: false
                    BuffyService.apply(this, overlay, wake)
                    result.success(true)
                }
                "showBubble" -> {
                    val text = call.argument<String>("text") ?: ""
                    BuffyService.showBubble(text)
                    result.success(true)
                }
                "setMascotHidden" -> {
                    val hidden = call.argument<Boolean>("hidden") ?: false
                    BuffyService.hideMascot(hidden)
                    result.success(true)
                }
                "setAppListening" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    BuffyService.setAppListening(on)
                    result.success(true)
                }
                "cancelAsk" -> {
                    BuffyService.cancelAsk()
                    result.success(true)
                }
                "hasNotificationAccess" -> {
                    result.success(BuffyNotifications.hasAccess(this))
                }
                "openNotificationAccess" -> {
                    BuffyNotifications.openSettings(this)
                    result.success(true)
                }
                "consumeMessage" -> {
                    result.success(BuffyNotifications.consumePending(this))
                }
                "setWatchedContacts" -> {
                    val contacts = call.argument<String>("contacts") ?: ""
                    BuffyNotifications.setWatchedContacts(this, contacts)
                    result.success(true)
                }
                "sendAppReply" -> {
                    val name = call.argument<String>("name") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    val app = call.argument<String>("app") ?: ""
                    val ok = BuffyNotifications.reply(this, app, name, body)
                    result.success(mapOf("ok" to ok))
                }
                "setMascotSettings" -> {
                    val showWords = call.argument<String>("showWords")
                        ?: call.argument<String>("showWord")
                        ?: BuffyService.DEFAULT_SHOW_WORD
                    val hide = call.argument<String>("hideWord")
                        ?: BuffyService.DEFAULT_HIDE_WORD
                    val name = call.argument<String>("name") ?: "Buffy"
                    // Dart sends the ARGB colour as a 32-bit int, so it may
                    // arrive as Long or Integer.
                    val color = (call.argument<Any>("color") as? Number)?.toInt()
                        ?: BuffyService.DEFAULT_BODY_COLOR
                    BuffyService.saveMascotSettings(this, showWords, hide, color, name)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onStart() {
        super.onStart()
        current = this
        BuffyService.updateAppVisible(true)
    }

    override fun onResume() {
        super.onResume()
        current = this
        BuffyService.updateAppVisible(true)
    }

    override fun onStop() {
        super.onStop()
        BuffyService.updateAppVisible(false)
    }

    override fun onDestroy() {
        if (current === this) current = null
        flutterReady = false
        super.onDestroy()
    }

    private fun requestMicPermission(result: MethodChannel.Result) {
        val granted = ContextCompat.checkSelfPermission(
            this, Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingMicResult?.success(false)
        pendingMicResult = result
        ActivityCompat.requestPermissions(
            this, arrayOf(Manifest.permission.RECORD_AUDIO), REQ_MIC
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_MIC) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingMicResult?.success(granted)
            pendingMicResult = null
        }
        if (requestCode == REQ_CONTACTS) {
            // Contacts is the one that matters; the dialer falls back to
            // ACTION_DIAL when CALL_PHONE is not allowed.
            pendingContactsResult?.success(hasContacts())
            pendingContactsResult = null
        }
    }

    /**
     * Asks for contacts and phone permission once, and returns the answer.
     * The caller can then finish the command that needed it.
     */
    private fun requestContactsPermission(result: MethodChannel.Result) {
        if (hasContacts()) {
            result.success(true)
            return
        }
        pendingContactsResult?.success(false)
        pendingContactsResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(
                Manifest.permission.READ_CONTACTS,
                Manifest.permission.CALL_PHONE,
            ),
            REQ_CONTACTS
        )
    }

    private fun openOverlaySettings() {
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
            }
        }
    }

    // ------------------------------------------------------------- app names

    /** Lower case, letters and digits only: "What's App" -> "whatsapp". */
    private fun norm(text: String): String =
        text.lowercase().replace(Regex("[^a-z0-9]"), "")

    /** Common short names the user says. */
    private val aliases = mapOf(
        "wa" to "whatsapp",
        "wp" to "whatsapp",
        "whatsappbusiness" to "whatsapp",
        "yt" to "youtube",
        "insta" to "instagram",
        "ig" to "instagram",
        "fb" to "facebook",
        "messenger" to "messenger",
        "gmaps" to "maps",
        "map" to "maps",
        "gmail" to "gmail",
        "mail" to "gmail",
        "phone" to "dialer",
        "dialer" to "dialer",
        "calc" to "calculator",
        "cam" to "camera",
        "settings" to "settings",
        "clock" to "clock",
        "alarm" to "clock",
    )

    /** Number of single-character edits between two words. */
    private fun editDistance(a: String, b: String): Int {
        if (a == b) return 0
        if (a.isEmpty()) return b.length
        if (b.isEmpty()) return a.length
        var prev = IntArray(b.length + 1) { it }
        var cur = IntArray(b.length + 1)
        for (i in 1..a.length) {
            cur[0] = i
            for (j in 1..b.length) {
                val cost = if (a[i - 1] == b[j - 1]) 0 else 1
                cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost)
            }
            val swap = prev
            prev = cur
            cur = swap
        }
        return prev[b.length]
    }

    /**
     * How well [wanted] matches [label] or [pkg]. 0 means no match.
     * Tolerates small spelling differences: "whatsapp" vs "what's app",
     * "instgram" vs "instagram".
     */
    private fun nameScore(wanted: String, label: String, pkg: String): Int {
        val l = norm(label)
        val p = norm(pkg)
        if (wanted.isEmpty() || l.isEmpty()) return 0
        if (wanted == l) return 100
        if (l.startsWith(wanted) || wanted.startsWith(l)) return 88
        if (l.contains(wanted) || wanted.contains(l)) return 74
        if (p.isNotEmpty() && p.contains(wanted)) return 70
        val allowed = when {
            wanted.length <= 3 -> 1
            wanted.length <= 7 -> 2
            else -> 3
        }
        if (editDistance(wanted, l) <= allowed) return 62
        if (p.isNotEmpty() && editDistance(wanted, p) <= allowed) return 55
        // The first letters match: "googlemaps" vs "googlemapsgo".
        if (wanted.length > 4 && l.contains(wanted.take(4))) return 45
        return 0
    }

    /** Finds an installed app whose label matches [name]. */
    private fun resolveApp(name: String): Pair<String, String>? {
        var wanted = norm(name)
        if (wanted.isEmpty()) return null
        aliases[wanted]?.let { wanted = it }
        val pm = packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val activities = pm.queryIntentActivities(launcher, 0)
        var bestPackage: String? = null
        var bestLabel: String? = null
        var bestScore = 0
        for (info in activities) {
            val label = info.loadLabel(pm).toString()
            val pkg = info.activityInfo.packageName
            val score = nameScore(wanted, label, pkg)
            if (score > bestScore) {
                bestScore = score
                bestPackage = pkg
                bestLabel = label
            }
        }
        val pkg = bestPackage ?: return null
        return pkg to (bestLabel ?: name)
    }

    /** Opens the app with its launcher intent. */
    private fun openApp(name: String): Map<String, Any?> {
        val app = resolveApp(name) ?: return mapOf("found" to false)
        return try {
            val launch = packageManager.getLaunchIntentForPackage(app.first)
            if (launch == null) {
                mapOf("found" to false)
            } else {
                launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(launch)
                mapOf("found" to true, "label" to app.second)
            }
        } catch (e: Exception) {
            mapOf("found" to false)
        }
    }

    /** Starts [intent], optionally fixed to one package. Never throws. */
    private fun tryLaunch(intent: Intent, pkg: String? = null): Boolean {
        return try {
            if (pkg != null) intent.setPackage(pkg)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            android.util.Log.i("BuffyBridge", "launched $intent")
            true
        } catch (e: Exception) {
            android.util.Log.i("BuffyBridge", "launch failed $intent pkg=$pkg: $e")
            false
        }
    }

    private fun openUrl(url: String): Boolean =
        tryLaunch(Intent(Intent.ACTION_VIEW, Uri.parse(url)))

    // -------------------------------------------------------- contacts

    private fun hasContacts(): Boolean = ContextCompat.checkSelfPermission(
        this, Manifest.permission.READ_CONTACTS
    ) == PackageManager.PERMISSION_GRANTED

    /**
     * Finds a contact name and phone number. Small spelling differences are
     * accepted, so "jon" finds "John".
     */
    private fun findContact(name: String): Pair<String, String>? {
        val wanted = norm(name)
        if (wanted.isEmpty() || !hasContacts()) return null
        var best: Pair<String, String>? = null
        var bestScore = 0
        val uri = ContactsContract.CommonDataKinds.Phone.CONTENT_URI
        val projection = arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER,
        )
        try {
            contentResolver.query(uri, projection, null, null, null)?.use { c ->
                val nameIdx =
                    c.getColumnIndex(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                val numIdx =
                    c.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
                if (nameIdx < 0 || numIdx < 0) return@use
                while (c.moveToNext()) {
                    val label = c.getString(nameIdx)?.trim().orEmpty()
                    val number = c.getString(numIdx)?.trim().orEmpty()
                    if (label.isEmpty() || number.isEmpty()) continue
                    val score = nameScore(wanted, label, "")
                    if (score > bestScore) {
                        bestScore = score
                        best = label to number
                    }
                }
            }
        } catch (_: Exception) {
            return null
        }
        return if (bestScore >= 55) best else null
    }

    /** Calls a contact by name. Asks for the contacts permission once. */
    private fun callContact(name: String): Map<String, Any?> {
        if (!hasContacts()) {
            return mapOf(
                "ok" to false,
                "needPermission" to true,
                "label" to "",
            )
        }
        val contact = findContact(name) ?: return mapOf("ok" to false)
        val number = contact.second
        val canCall = ContextCompat.checkSelfPermission(
            this, Manifest.permission.CALL_PHONE
        ) == PackageManager.PERMISSION_GRANTED
        val uri = Uri.parse("tel:${Uri.encode(number)}")
        val action = if (canCall) Intent.ACTION_CALL else Intent.ACTION_DIAL
        if (tryLaunch(Intent(action, uri))) {
            return mapOf("ok" to true, "label" to contact.first)
        }
        return mapOf("ok" to false)
    }

    /**
     * Opens a chat with the contact and puts [body] in the text box.
     * WhatsApp takes the text from a web link; SMS takes it as an extra.
     * Nothing is sent: the user presses send.
     */
    private fun sendMessage(name: String, body: String, app: String): Map<String, Any?> {
        if (!hasContacts()) {
            return mapOf("ok" to false, "needPermission" to true, "label" to "")
        }
        val contact = findContact(name) ?: return mapOf("ok" to false)
        val digits = contact.second.filter { it.isDigit() || it == '+' }
            .replace("+", "")
        val enc = Uri.encode(body)
        val key = app.trim().lowercase()

        if (key.contains("whats") || key.isEmpty()) {
            val link = "https://wa.me/$digits?text=$enc"
            if (tryLaunch(Intent(Intent.ACTION_VIEW, Uri.parse(link)), "com.whatsapp"))
                return mapOf("ok" to true, "label" to contact.first)
            if (tryLaunch(Intent(Intent.ACTION_VIEW, Uri.parse(link)), "com.whatsapp.w4b"))
                return mapOf("ok" to true, "label" to contact.first)
        }
        if (key.contains("telegram")) {
            val link = "https://t.me/share/url?url=&text=$enc"
            if (tryLaunch(Intent(Intent.ACTION_VIEW, Uri.parse(link)), "org.telegram.messenger"))
                return mapOf("ok" to true, "label" to contact.first)
        }
        // Phone messages (SMS): the app opens with the number and text ready.
        val sms = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:$digits")).apply {
            putExtra("sms_body", body)
        }
        if (tryLaunch(sms)) return mapOf("ok" to true, "label" to contact.first)
        if (openUrl("https://wa.me/$digits?text=$enc"))
            return mapOf("ok" to true, "label" to contact.first)
        return mapOf("ok" to false)
    }

    // ------------------------------------------------------------- alarms

    /**
     * Sets a clock alarm for [hour]:[minute].
     *
     * It tries an explicit clock package first, then lets the system pick.
     * If no clock app takes the silent request, it opens the clock with the
     * time filled in, and the user taps Save. Returns "set", "screen" or
     * "failed", and logs the exact reason of every failed attempt.
     */
    private fun setAlarm(hour: Int, minute: Int, label: String): Map<String, Any?> {
        val tag = "BuffyBridge"
        if (hour !in 0..23 || minute !in 0..59) {
            Log.w(tag, "alarm failed: bad time $hour:$minute")
            return mapOf("ok" to false, "reason" to "bad time")
        }
        // Clock apps used by common phone makers.
        val clockPackages = listOf(
            "com.google.android.deskclock",
            "com.android.deskclock",
            "com.sec.android.app.clockpackage",
            "com.coloros.alarmclock",
            "com.oplus.alarmclock",
            "com.miui.clock",
            "com.oneplus.deskclock",
            "com.transsion.clock",
        )
        fun alarmIntent(skipUi: Boolean) = Intent(AlarmClock.ACTION_SET_ALARM).apply {
            putExtra(AlarmClock.EXTRA_HOUR, hour)
            putExtra(AlarmClock.EXTRA_MINUTES, minute)
            putExtra(AlarmClock.EXTRA_SKIP_UI, skipUi)
            if (label.isNotEmpty()) putExtra(AlarmClock.EXTRA_MESSAGE, label)
        }

        // 1. Silent set in an explicit clock app.
        for (pkg in clockPackages) {
            if (tryLaunch(alarmIntent(true), pkg)) {
                Log.i(tag, "alarm $hour:$minute set in $pkg")
                return mapOf("ok" to true, "needsConfirm" to false)
            }
        }
        // 2. Silent set in whichever clock app the system picks.
        if (tryLaunch(alarmIntent(true))) {
            Log.i(tag, "alarm $hour:$minute set by the system clock")
            return mapOf("ok" to true, "needsConfirm" to false)
        }
        // 3. Open the clock with the time ready. The user taps Save.
        for (pkg in clockPackages) {
            if (tryLaunch(alarmIntent(false), pkg)) {
                Log.i(tag, "alarm $hour:$minute opened in $pkg, waiting for Save")
                return mapOf("ok" to true, "needsConfirm" to true)
            }
        }
        if (tryLaunch(alarmIntent(false))) {
            Log.i(tag, "alarm $hour:$minute opened in the system clock")
            return mapOf("ok" to true, "needsConfirm" to true)
        }
        Log.e(tag, "alarm $hour:$minute failed in every clock app")
        return mapOf("ok" to false, "reason" to "no clock app accepted the alarm")
    }

    // ------------------------------------------------------- search and play

    /**
     * Runs a search inside a named app (YouTube, Spotify, Maps, Play Store,
     * browser), or opens the app and reports that it takes no search text.
     */
    private fun searchInApp(query: String, app: String): Map<String, Any?> {
        val q = query.trim()
        if (q.isEmpty()) return mapOf("ok" to false)
        val enc = Uri.encode(q)
        val key = app.trim().lowercase()

        when {
            key.contains("youtube") || key == "yt" -> {
                if (tryLaunch(
                        Intent(
                            Intent.ACTION_VIEW,
                            Uri.parse("vnd.youtube://results?search_query=$enc")
                        ), "com.google.android.youtube"
                    )
                ) return mapOf("ok" to true, "label" to "YouTube")
                if (tryLaunch(
                        Intent(
                            Intent.ACTION_VIEW,
                            Uri.parse("https://www.youtube.com/results?search_query=$enc")
                        ), "com.google.android.youtube"
                    )
                ) return mapOf("ok" to true, "label" to "YouTube")
                if (openUrl("https://www.youtube.com/results?search_query=$enc"))
                    return mapOf("ok" to true, "label" to "your browser")
                return mapOf("ok" to false)
            }

            key.contains("spotify") -> {
                val uri = Uri.parse("spotify:search:$enc")
                for (pkg in listOf("com.spotify.music", "com.spotify.android")) {
                    if (tryLaunch(Intent(Intent.ACTION_VIEW, uri), pkg))
                        return mapOf("ok" to true, "label" to "Spotify")
                }
                if (openUrl("https://open.spotify.com/search/$enc"))
                    return mapOf("ok" to true, "label" to "your browser")
                return mapOf("ok" to false)
            }

            key.contains("map") -> {
                if (tryLaunch(
                        Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=$enc")),
                        "com.google.android.apps.maps"
                    )
                ) return mapOf("ok" to true, "label" to "Google Maps")
                if (openUrl("https://www.google.com/maps/search/?api=1&query=$enc"))
                    return mapOf("ok" to true, "label" to "your browser")
                return mapOf("ok" to false)
            }

            key.contains("play store") || key == "playstore" || key == "store" -> {
                if (tryLaunch(
                        Intent(Intent.ACTION_VIEW, Uri.parse("market://search?q=$enc")),
                        "com.android.vending"
                    )
                ) return mapOf("ok" to true, "label" to "Play Store")
                if (openUrl("https://play.google.com/store/search?q=$enc"))
                    return mapOf("ok" to true, "label" to "your browser")
                return mapOf("ok" to false)
            }

            key.isEmpty() || key.contains("google") || key.contains("browser") ||
                key.contains("chrome") || key.contains("internet") || key.contains("web") -> {
                if (openUrl("https://www.google.com/search?q=$enc")) {
                    val label = if (key.contains("google")) "Google" else "your browser"
                    return mapOf("ok" to true, "label" to label)
                }
                return mapOf("ok" to false)
            }

            else -> {
                val found = resolveApp(key) ?: return mapOf("ok" to false)
                val launch = packageManager.getLaunchIntentForPackage(found.first)
                    ?: return mapOf("ok" to false)
                return try {
                    launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(launch)
                    mapOf("ok" to true, "label" to found.second, "appOnly" to true)
                } catch (e: Exception) {
                    mapOf("ok" to false)
                }
            }
        }
    }

    /** Opens one YouTube video directly in the player. */
    private fun playYouTube(videoId: String): Boolean {
        val id = videoId.trim()
        if (!Regex("[A-Za-z0-9_-]{6,20}").matches(id)) return false
        if (tryLaunch(
                Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse("vnd.youtube://watch?v=$id&autoplay=1")
                ), "com.google.android.youtube"
            )
        ) return true
        return openUrl("https://www.youtube.com/watch?v=$id")
    }

    /** Opens the dialer with text typed in. It never places a call. */
    private fun dial(number: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:${Uri.encode(number)}"))
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
