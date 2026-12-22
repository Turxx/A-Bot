package com.gutzz.companion

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.ActivityManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.PixelFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.MotionEvent
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.DisplayMetrics
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.util.Locale
import kotlin.math.hypot
import kotlin.random.Random

/**
 * One foreground service for the screen helper:
 *  - shows the walking Buffy mascot over the home screen and asks questions
 *  - listens for "Hey Buffy", asks "What do you want?" out loud and sends
 *    the next words to the app
 * The mic and overlay pause while Buffy's own app is in front.
 */
class BuffyService : Service() {
    companion object {
        private const val TAG = "BuffyService"
        private const val ACTION_SYNC = "com.gutzz.companion.action.SYNC"
        private const val NOTIF_ID = 7001
        private const val CHANNEL_ID = "buffy_float"
        private const val MODE_NONE = 0
        private const val MODE_WAKE = 1
        private const val MODE_CMD = 2

        private const val PREFS = "buffy_mascot"
        private const val KEY_SHOW = "show_word"
        private const val KEY_SHOW_WORDS = "show_words"
        private const val KEY_NAME = "name"
        private const val KEY_HIDE = "hide_word"
        private const val KEY_COLOR = "body_color"
        private const val KEY_X = "pos_x"
        private const val KEY_Y = "pos_y"

        const val DEFAULT_SHOW_WORD = "hey buffy"
        const val DEFAULT_HIDE_WORD = "boom"
        val DEFAULT_BODY_COLOR = 0xFF74B955.toInt()

        /** Words the user picked. Defaults are "hey buffy" and "boom". */
        @Volatile
        var showWord = DEFAULT_SHOW_WORD

        /** All call words. "buffy" alone always works too. */
        @Volatile
        var showWords: List<String> = listOf("hey buffy", "buffy")

        /** Name the user gave the companion. */
        @Volatile
        var companionName = "Buffy"

        @Volatile
        var hideWord = DEFAULT_HIDE_WORD

        /** All hide words, split on commas. */
        @Volatile
        var hideWords: List<String> = listOf(DEFAULT_HIDE_WORD.lowercase(Locale.US))

        @Volatile
        var bodyColor = DEFAULT_BODY_COLOR

        @Volatile
        var overlayOn = false

        @Volatile
        var wakeOn = false

        @Volatile
        var appVisible = false

        /** True when the user hid the mascot with a word like "boom". */
        @Volatile
        var mascotHidden = false

        /** True while the app itself records a voice command. */
        @Volatile
        var appMicOn = false

        @Volatile
        private var instance: BuffyService? = null

        fun apply(context: Context, overlay: Boolean, wake: Boolean) {
            overlayOn = overlay
            wakeOn = wake
            Log.i(TAG, "apply overlay=$overlay wake=$wake")
            val intent = Intent(context, BuffyService::class.java).setAction(ACTION_SYNC)
            if (overlay || wake) {
                try {
                    ContextCompat.startForegroundService(context, intent)
                } catch (_: Exception) {
                }
            } else {
                try {
                    context.stopService(intent)
                } catch (_: Exception) {
                }
            }
        }

        fun updateAppVisible(visible: Boolean) {
            appVisible = visible
            instance?.onAppVisibilityChanged()
        }

        fun showBubble(text: String) {
            instance?.postReply(text)
        }

        /**
         * Pauses the wake word while the app records a command, and starts
         * it again when the app is done. One microphone user at a time.
         */
        fun setAppListening(on: Boolean) {
            appMicOn = on
            Log.i(TAG, "appMicOn=$on")
            val service = instance ?: return
            if (on) {
                service.stopSpeech()
            } else {
                service.applyState()
                service.resumeWake(300)
            }
        }

        /** The user closed the in-app question. Stop asking and listen again. */
        fun cancelAsk() {
            Log.i(TAG, "ask cancelled in app")
            instance?.let {
                it.stopSpeech()
                it.resumeWake(200)
            }
        }

        /** Hides or shows the mascot. The wake word still works while hidden. */
        fun hideMascot(hidden: Boolean) {
            mascotHidden = hidden
            instance?.applyMascotHidden(hidden)
        }

        fun mascotPrefs(context: Context) =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        /** Saves the words, the name and the body colour the user picked. */
        fun saveMascotSettings(
            context: Context,
            show: String,
            hide: String,
            color: Int,
            name: String = "Buffy",
        ) {
            val list = show.split(',', '\n')
                .map { it.trim().lowercase(Locale.US) }
                .filter { it.isNotEmpty() }
            showWords = if (list.isEmpty()) listOf(DEFAULT_SHOW_WORD.lowercase(Locale.US))
                else list
            showWord = showWords.first()
            hideWord = hide.trim().ifEmpty { DEFAULT_HIDE_WORD }
            val hideList = hideWord.split(',', '\n')
                .map { it.trim().lowercase(Locale.US) }
                .filter { it.isNotEmpty() }
            hideWords = if (hideList.isEmpty())
                listOf(DEFAULT_HIDE_WORD.lowercase(Locale.US)) else hideList
            companionName = name.trim().ifEmpty { "Buffy" }
            bodyColor = color
            mascotPrefs(context).edit()
                .putString(KEY_SHOW, showWord)
                .putString(KEY_SHOW_WORDS, showWords.joinToString(","))
                .putString(KEY_HIDE, hideWord)
                .putString(KEY_NAME, companionName)
                .putInt(KEY_COLOR, bodyColor)
                .apply()
            Log.i(
                TAG,
                "settings show=\"$showWords\" hide=\"$hideWord\" color=$bodyColor " +
                    "name=\"$companionName\""
            )
            instance?.onMascotSettingsChanged()
        }

        /** True when [text] says any call word. "buffy" always counts. */
        fun callsBuffy(text: String): Boolean {
            val words = showWords + "buffy"
            return words.any { instance?.saysPhrase(text, it, fuzzy = true) == true }
        }

        /** True when [text] says any hide word. */
        fun callsHide(text: String): Boolean {
            val words = hideWords + DEFAULT_HIDE_WORD
            return words.any { instance?.saysPhrase(text, it) == true }
        }
    }

    private val main = Handler(Looper.getMainLooper())
    private var wm: WindowManager? = null
    private var canvasView: BuffyOverlayView? = null
    private var touchView: View? = null
    private var overlayAdded = false
    private var touchParams: WindowManager.LayoutParams? = null
    private var touchSize = 0

    private var recognizer: SpeechRecognizer? = null
    private var mode = MODE_NONE
    private var asking = false
    private var lastPartial = ""
    private var commandRetries = 0
    private var screenOn = true
    private var watchdog: Runnable? = null
    private var ttsFallback: Runnable? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false


    private val questions = listOf(
        "What do you want?",
        "Need a reminder?",
        "Should I search something for you?",
        "Want to add something to your list?",
    )

    private val proactive = object : Runnable {
        override fun run() {
            if (overlayAdded && canvasView != null && mode == MODE_NONE &&
                !asking && !appInFront()
            ) {
                canvasView?.setBubble(questions.random(), 7)
            }
            main.postDelayed(this, Random.nextLong(70_000, 110_000))
        }
    }

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    screenOn = false
                    stopSpeech()
                }
                Intent.ACTION_SCREEN_ON -> {
                    screenOn = true
                    applyState()
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        val prefs = companionPrefs()
        showWord = prefs.getString(KEY_SHOW, DEFAULT_SHOW_WORD) ?: DEFAULT_SHOW_WORD
        val joined = prefs.getString(KEY_SHOW_WORDS, null)
            ?: prefs.getString(KEY_SHOW, DEFAULT_SHOW_WORD)
            ?: DEFAULT_SHOW_WORD
        showWords = joined.split(',').map { it.trim() }.filter { it.isNotEmpty() }
        if (showWords.isEmpty()) showWords = listOf(DEFAULT_SHOW_WORD)
        companionName = prefs.getString(KEY_NAME, "Buffy") ?: "Buffy"
        hideWord = prefs.getString(KEY_HIDE, DEFAULT_HIDE_WORD) ?: DEFAULT_HIDE_WORD
        val hideList = hideWord.split(',').map { it.trim() }.filter { it.isNotEmpty() }
        hideWords = if (hideList.isEmpty()) listOf(DEFAULT_HIDE_WORD) else hideList
        bodyColor = prefs.getInt(KEY_COLOR, DEFAULT_BODY_COLOR)
        wm = getSystemService(WindowManager::class.java)
        screenOn = getSystemService(PowerManager::class.java)?.isInteractive ?: true
        createChannel()
        initTts()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(screenReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(screenReceiver, filter)
            }
        } catch (_: Exception) {
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        if (!overlayOn && !wakeOn) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!enterForeground()) {
            stopSelf()
            return START_NOT_STICKY
        }
        applyState()
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun hasMic(): Boolean = ContextCompat.checkSelfPermission(
        this, Manifest.permission.RECORD_AUDIO
    ) == PackageManager.PERMISSION_GRANTED

    private fun enterForeground(): Boolean {
        return try {
            val notification = buildNotification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val type = if (hasMic()) ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                else ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                startForeground(NOTIF_ID, notification, type)
            } else {
                startForeground(NOTIF_ID, notification)
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java) ?: return
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID, "Buffy on screen", NotificationManager.IMPORTANCE_LOW
                )
                channel.description =
                    "Shows when Buffy walks on your screen or listens for \"Hey Buffy\"."
                channel.setShowBadge(false)
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(): Notification {
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val text = when {
            overlayOn && wakeOn -> "On your screen. Say \"$showWord\"."
            overlayOn -> "On your screen."
            else -> "Listening for \"$showWord\"."
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_buffy)
            .setContentTitle(companionName)
            .setContentText(text)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun updateNotification() {
        try {
            val nm = getSystemService(NotificationManager::class.java)
            nm?.notify(NOTIF_ID, buildNotification())
        } catch (_: Exception) {
        }
    }

    // ------------------------------------------------------------- overlay

    /**
     * True when the Buffy app is really in front. The activity flag can stay
     * false after a process restart, so the process importance is checked too.
     */
    private fun appInFront(): Boolean {
        if (appVisible) return true
        return try {
            val am = getSystemService(ActivityManager::class.java) ?: return false
            val procs = am.runningAppProcesses ?: return false
            procs.any {
                it.processName == packageName &&
                    it.importance <= ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun companionPrefs() = getSharedPreferences(PREFS, MODE_PRIVATE)

    private fun onMascotSettingsChanged() {
        canvasView?.setBodyColor(bodyColor)
        updateNotification()
    }

    /** Words of a phrase or sentence, lower case and without punctuation. */
    private fun wordsOf(text: String): List<String> =
        text.lowercase(Locale.US)
            .replace(Regex("[^a-z0-9]+"), " ")
            .trim()
            .split(' ')
            .filter { it.isNotEmpty() }

    /**
     * True when every word of [phrase] appears in [text], in the same order.
     * With [fuzzy] on, a word may be a common mishearing of the call word:
     * the phone often writes "Buffy" as "Bassi", "Buzzy" or "Buffi".
     */
    fun saysPhrase(text: String, phrase: String, fuzzy: Boolean = false): Boolean {
        val need = wordsOf(phrase)
        if (need.isEmpty()) return false
        var i = 0
        for (w in wordsOf(text)) {
            if (w == need[i] || (fuzzy && isCloseWord(w, need[i]))) i++
            if (i == need.size) return true
        }
        return false
    }

    /**
     * Words the speech recognizer uses in place of "buffy". Only these fixed
     * names are accepted, so "buddy" or "baby" do not wake her.
     */
    private val buffyHearings = setOf(
        "buffy", "buffi", "buffie", "buffyy", "bassi", "basi", "bassi",
        "buzzi", "buzzy", "bussi", "bussy", "boofy", "boofi", "baffy",
        "puffy", "bapy", "bappy", "boffy",
    )

    /** One small spelling difference, or a known mishearing of the name. */
    private fun isCloseWord(heard: String, wanted: String): Boolean {
        if (heard == wanted) return true
        if (wanted == "buffy") return heard in buffyHearings
        if (wanted.length < 4) return false
        // Allow one wrong letter in a longer name: "gutz" for "gutzz".
        if (wanted.length >= 5 && editDistance(heard, wanted) <= 1) return true
        if (wanted.length >= 7 && editDistance(heard, wanted) <= 2) return true
        return false
    }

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
                cur[j] = minOf(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
            }
            val swap = prev
            prev = cur
            cur = swap
        }
        return prev[b.length]
    }

    /** "Boom" (or the word the user picked) hides the mascot at once. */
    private fun hideByWord() {
        Log.i(TAG, "hide word heard")
        mode = MODE_NONE
        asking = false
        clearWatchdog()
        try {
            recognizer?.cancel()
        } catch (_: Exception) {
        }
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
        if (!mascotHidden) {
            mascotHidden = true
            applyMascotHidden(true)
        }
        // Let the app hide its own mascot too.
        MainActivity.deliverHide()
        MainActivity.deliverAskDone()
        resumeWake(500)
    }

    private fun openBuffyApp() {
        try {
            startActivity(
                Intent(this, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            )
        } catch (_: Exception) {
        }
    }

    private fun savePosition(x: Float, y: Float) {
        companionPrefs().edit().putFloat(KEY_X, x).putFloat(KEY_Y, y).apply()
    }

    /** Drag moves the mascot, one tap asks, a double tap opens the app. */
    private fun makeTouchHandler(
        view: BuffyOverlayView,
        touch: View,
        params: WindowManager.LayoutParams,
        width: Int,
        height: Int,
    ): View.OnTouchListener {
        val slop = 8 * resources.displayMetrics.density
        return object : View.OnTouchListener {
            private var downX = 0f
            private var downY = 0f
            private var lastX = 0f
            private var lastY = 0f
            private var dragging = false
            private var lastTapAt = 0L

            override fun onTouch(v: View, event: MotionEvent): Boolean {
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        downX = event.rawX
                        downY = event.rawY
                        lastX = event.rawX
                        lastY = event.rawY
                        dragging = false
                    }

                    MotionEvent.ACTION_MOVE -> {
                        if (hypot(event.rawX - downX, event.rawY - downY) > slop) {
                            dragging = true
                        }
                        if (dragging) {
                            view.placeAt(
                                view.anchorX + (event.rawX - lastX),
                                view.anchorY + (event.rawY - lastY),
                            )
                            params.x = (view.anchorX - touchSize / 2).toInt()
                            params.y = (view.anchorY - touchSize / 2).toInt()
                            try {
                                wm?.updateViewLayout(touch, params)
                            } catch (_: Exception) {
                            }
                        }
                        lastX = event.rawX
                        lastY = event.rawY
                    }

                    MotionEvent.ACTION_UP -> {
                        if (dragging) {
                            savePosition(view.anchorX / width, view.anchorY / height)
                            Log.i(TAG, "mascot moved to ${view.anchorX},${view.anchorY}")
                        } else {
                            val now = System.currentTimeMillis()
                            if (now - lastTapAt < 350) {
                                lastTapAt = 0L
                                openBuffyApp()
                            } else {
                                lastTapAt = now
                                beginAsk()
                            }
                        }
                    }
                }
                return true
            }
        }
    }

    private fun applyMascotHidden(hidden: Boolean) {
        Log.i(TAG, "mascotHidden=$hidden")
        if (hidden) {
            canvasView?.setBubble("Okay, bye!", 2)
            main.postDelayed({ if (mascotHidden) removeOverlay() }, 900)
        } else {
            applyState()
        }
    }

    private fun applyState() {
        // Buffy's own screens already show her, so the floating mascot stays
        // off them. She shows on the home screen and in other apps.
        if (overlayOn && !mascotHidden && !appInFront() && Settings.canDrawOverlays(this)) {
            addOverlay()
        } else {
            removeOverlay()
        }
        updateNotification()
        if (shouldWake()) {
            if (mode == MODE_NONE && !asking) resumeWake(200)
        } else {
            stopSpeech()
        }
    }

    private fun onAppVisibilityChanged() {
        Log.i(TAG, "appVisible=$appVisible mode=$mode asking=$asking")
        // A new screen means the old ask is over; the wake loop runs again.
        if (appInFront()) {
            asking = false
            if (mode == MODE_CMD) mode = MODE_NONE
            MainActivity.deliverAskDone()
        }
        applyState()
        if (shouldWake() && mode == MODE_NONE && !asking) resumeWake(250)
    }

    // Listening also runs while Buffy's app is open, so the in-app mascot
    // can answer the call word. The app mic pauses it (appMicOn).
    private fun shouldWake(): Boolean = wakeOn && !appMicOn && screenOn

    private fun addOverlay() {
        if (overlayAdded) return
        val manager = wm ?: return
        val width: Int
        val height: Int
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = manager.maximumWindowMetrics.bounds
            width = bounds.width()
            height = bounds.height()
        } else {
            val dm = DisplayMetrics()
            @Suppress("DEPRECATION")
            manager.defaultDisplay.getRealMetrics(dm)
            width = dm.widthPixels
            height = dm.heightPixels
        }
        if (width <= 0 || height <= 0) return

        val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else
            @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

        val density = resources.displayMetrics.density
        touchSize = (130 * density).toInt()

        val prefs = companionPrefs()
        val xPct = prefs.getFloat(KEY_X, 0.5f)
        val yPct = prefs.getFloat(KEY_Y, 0.88f)

        val view = BuffyOverlayView(this)
        view.configure(width, height, xPct, yPct)
        view.setBodyColor(bodyColor)
        val startX = view.anchorX
        val startY = view.anchorY

        val canvasParams = WindowManager.LayoutParams(
            width, height, overlayType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        )
        canvasParams.gravity = Gravity.TOP or Gravity.START

        val touch = FrameLayout(this)
        val tParams = WindowManager.LayoutParams(
            touchSize, touchSize, overlayType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSPARENT,
        )
        tParams.gravity = Gravity.TOP or Gravity.START
        tParams.x = (startX - touchSize / 2).toInt()
        tParams.y = (startY - touchSize / 2).toInt()

        // Drag to move, one tap to talk, two taps to open the app.
        touch.setOnTouchListener(makeTouchHandler(view, touch, tParams, width, height))

        try {
            manager.addView(view, canvasParams)
            manager.addView(touch, tParams)
            canvasView = view
            touchView = touch
            touchParams = tParams
            overlayAdded = true
            view.setBubble("Hi, I am $companionName!", 4)
            main.removeCallbacks(proactive)
            main.postDelayed(proactive, 18_000)
        } catch (e: Exception) {
            removeOverlay()
        }
    }

    private fun removeOverlay() {
        main.removeCallbacks(proactive)
        val manager = wm
        canvasView?.let {
            try {
                manager?.removeView(it)
            } catch (_: Exception) {
            }
        }
        touchView?.let {
            try {
                manager?.removeView(it)
            } catch (_: Exception) {
            }
        }
        canvasView = null
        touchView = null
        touchParams = null
        overlayAdded = false
    }

    private fun postReply(text: String) {
        if (!overlayOn || mascotHidden || appInFront()) return
        val clean = text.trim()
        if (clean.isEmpty()) return
        canvasView?.setBubble(clean, 6)
    }

    // ------------------------------------------------------------- wake word

    private fun initTts() {
        try {
            tts = TextToSpeech(this) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    try {
                        tts?.language = Locale.US
                        ttsReady = true
                    } catch (_: Exception) {
                    }
                }
            }
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) = onAskSpoken()
                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = onAskSpoken()
                override fun onError(utteranceId: String?, errorCode: Int) = onAskSpoken()
            })
        } catch (_: Exception) {
            tts = null
        }
    }

    private fun onAskSpoken() {
        main.postDelayed({
            if (asking && mode == MODE_NONE) {
                asking = false
                startCommandListening()
            }
        }, 260)
    }

    private fun ensureRecognizer(): SpeechRecognizer? {
        if (recognizer != null) return recognizer
        if (!SpeechRecognizer.isRecognitionAvailable(this)) return null
        return try {
            val r = SpeechRecognizer.createSpeechRecognizer(this)
            r.setRecognitionListener(listener)
            recognizer = r
            r
        } catch (_: Exception) {
            null
        }
    }

    private fun resetRecognizer() {
        val r = recognizer
        recognizer = null
        try {
            r?.cancel()
            r?.destroy()
        } catch (_: Exception) {
        }
    }

    private fun speechIntent(): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "en-US")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
            // Ask the phone to expect your call and hide words, so names like
            // "Buffy" are written correctly more often.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val bias = ArrayList<String>()
                bias.addAll(showWords)
                bias.addAll(hideWords)
                putStringArrayListExtra(
                    "android.speech.extra.BIASING_STRINGS", bias
                )
            }
        }

    private fun clearWatchdog() {
        watchdog?.let { main.removeCallbacks(it) }
        watchdog = null
    }

    private fun setWatchdog(ms: Long, action: () -> Unit) {
        clearWatchdog()
        val r = Runnable {
            watchdog = null
            action()
        }
        watchdog = r
        main.postDelayed(r, ms)
    }

    private fun stopSpeech() {
        mode = MODE_NONE
        asking = false
        commandRetries = 0
        clearWatchdog()
        ttsFallback?.let { main.removeCallbacks(it) }
        ttsFallback = null
        try {
            recognizer?.cancel()
        } catch (_: Exception) {
        }
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
    }

    private fun resumeWake(delayMs: Long) {
        if (mode == MODE_WAKE) mode = MODE_NONE
        if (!shouldWake()) return
        main.postDelayed({
            if (shouldWake() && mode == MODE_NONE && !asking) startWakeListening()
        }, delayMs.coerceAtLeast(0))
    }

    private fun startWakeListening() {
        if (!shouldWake()) return
        if (mode != MODE_NONE || asking) return
        val r = ensureRecognizer()
        if (r == null) {
            canvasView?.setBubble("Speech recognition is not available on this phone.", 5)
            return
        }
        mode = MODE_WAKE
        lastPartial = ""
        clearWatchdog()
        Log.i(TAG, "startWakeListening")
        try {
            r.cancel()
        } catch (_: Exception) {
        }
        main.postDelayed({
            if (mode != MODE_WAKE) return@postDelayed
            try {
                r.startListening(speechIntent())
                setWatchdog(12_000) {
                    if (mode == MODE_WAKE) {
                        mode = MODE_NONE
                        try {
                            r.cancel()
                        } catch (_: Exception) {
                        }
                        resumeWake(250)
                    }
                }
            } catch (_: Exception) {
                mode = MODE_NONE
                resumeWake(900)
            }
        }, 140)
    }

    private fun beginAsk() {
        Log.i(TAG, "beginAsk appVisible=$appVisible hidden=$mascotHidden asking=$asking mode=$mode")
        // "Hey Buffy" brings the mascot back when the user hid her.
        if (mascotHidden) {
            mascotHidden = false
            applyState()
        }
        if (asking || mode == MODE_CMD) return
        // Ask in the app when the app is the screen the user looks at.
        if (appInFront()) MainActivity.deliverAsk()
        if (!hasMic()) {
            // No microphone permission: open the app so the user can fix it.
            try {
                startActivity(
                    Intent(this, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                )
            } catch (_: Exception) {
            }
            return
        }
        asking = true
        mode = MODE_NONE
        commandRetries = 0
        clearWatchdog()
        try {
            recognizer?.cancel()
        } catch (_: Exception) {
        }
        canvasView?.setBubble("What do you want?", 8)

        ttsFallback?.let { main.removeCallbacks(it) }
        val fallback = Runnable {
            ttsFallback = null
            if (asking && mode == MODE_NONE) {
                asking = false
                startCommandListening()
            }
        }
        ttsFallback = fallback
        main.postDelayed(fallback, 2500)

        var spoke = false
        try {
            val engine = tts
            if (ttsReady && engine != null) {
                spoke = engine.speak(
                    "What do you want?", TextToSpeech.QUEUE_FLUSH, null, "ask"
                ) == TextToSpeech.SUCCESS
            }
        } catch (_: Exception) {
            spoke = false
        }
        if (!spoke) {
            main.postDelayed({
                if (asking && mode == MODE_NONE) {
                    asking = false
                    startCommandListening()
                }
            }, 600)
        }
    }

    private fun startCommandListening() {
        if (appMicOn) {
            asking = false
            mode = MODE_NONE
            return
        }
        val r = ensureRecognizer()
        if (r == null) {
            mode = MODE_NONE
            canvasView?.setBubble("Speech recognition is not available on this phone.", 5)
            resumeWake(1500)
            return
        }
        asking = false
        mode = MODE_CMD
        lastPartial = ""
        Log.i(TAG, "startCommandListening")
        canvasView?.setBubble("What do you want?", 9)
        clearWatchdog()
        try {
            r.cancel()
        } catch (_: Exception) {
        }
        main.postDelayed({
            if (mode != MODE_CMD) return@postDelayed
            try {
                r.startListening(speechIntent())
                setWatchdog(9_000) {
                    if (mode == MODE_CMD) {
                        val partial = lastPartial.trim()
                        if (partial.isNotEmpty()) finishCommand(partial)
                        else commandFailed()
                    }
                }
            } catch (_: Exception) {
                commandFailed()
            }
        }, 300)
    }

    private fun commandFailed() {
        Log.i(TAG, "commandFailed")
        mode = MODE_NONE
        asking = false
        commandRetries = 0
        clearWatchdog()
        try {
            recognizer?.cancel()
        } catch (_: Exception) {
        }
        canvasView?.setBubble("I did not hear you.", 3)
        MainActivity.deliverAskDone()
        if (shouldWake()) {
            main.postDelayed({
                if (shouldWake() && mode == MODE_NONE && !asking) startWakeListening()
            }, 1200)
        }
    }

    private fun finishCommand(command: String) {
        val text = command.trim()
        Log.i(TAG, "command heard: $text")
        mode = MODE_NONE
        asking = false
        commandRetries = 0
        clearWatchdog()
        try {
            recognizer?.cancel()
        } catch (_: Exception) {
        }
        if (text.isEmpty()) {
            commandFailed()
            return
        }
        val delivered = MainActivity.deliverToFlutter(text)
        MainActivity.deliverAskDone()
        if (!delivered) {
            MainActivity.pendingCommand = text
            try {
                startActivity(
                    Intent(this, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                )
            } catch (_: Exception) {
            }
        }
        if (shouldWake()) {
            main.postDelayed({
                if (shouldWake() && mode == MODE_NONE && !asking) startWakeListening()
            }, 1400)
        }
    }

    private val listener = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}

        override fun onPartialResults(partialResults: Bundle?) {
            val text = partialResults
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()?.trim().orEmpty()
            if (text.isEmpty()) return
            if (mode == MODE_WAKE) {
                if (callsBuffy(text)) {
                    Log.i(TAG, "show word in partial: $text")
                    mode = MODE_NONE
                    clearWatchdog()
                    try {
                        recognizer?.cancel()
                    } catch (_: Exception) {
                    }
                    beginAsk()
                } else if (callsHide(text)) {
                    hideByWord()
                }
            } else if (mode == MODE_CMD) {
                if (callsHide(text)) {
                    hideByWord()
                    return
                }
                lastPartial = text
                canvasView?.setBubble(text, 8)
            }
        }

        override fun onResults(results: Bundle?) {
            val text = results
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()?.trim().orEmpty()
            if (mode == MODE_WAKE) {
                mode = MODE_NONE
                clearWatchdog()
                if (text.isNotEmpty()) Log.i(TAG, "wake result: $text")
                if (callsBuffy(text)) {
                    try {
                        recognizer?.cancel()
                    } catch (_: Exception) {
                    }
                    beginAsk()
                } else if (callsHide(text)) {
                    hideByWord()
                } else {
                    resumeWake(200)
                }
            } else if (mode == MODE_CMD) {
                val command = if (text.isNotEmpty()) text else lastPartial.trim()
                if (command.isNotEmpty() && callsHide(command)) {
                    // "Boom" hides her, even while she waits for a command.
                    hideByWord()
                } else if (command.isNotEmpty()) {
                    finishCommand(command)
                } else {
                    commandFailed()
                }
            }
        }

        override fun onError(error: Int) {
            if (mode == MODE_WAKE || mode == MODE_CMD) Log.i(TAG, "recognizer error $error mode=$mode")
            if (mode == MODE_WAKE) {
                if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                    mode = MODE_NONE
                    canvasView?.setBubble("Allow microphone for Buffy.", 4)
                    return
                }
                mode = MODE_NONE
                if (error == SpeechRecognizer.ERROR_CLIENT) resetRecognizer()
                resumeWake(if (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) 1000 else 300)
            } else if (mode == MODE_CMD) {
                if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                    commandFailed()
                    return
                }
                val partial = lastPartial.trim()
                if (partial.isNotEmpty()) {
                    finishCommand(partial)
                } else if ((error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY ||
                        error == SpeechRecognizer.ERROR_CLIENT) && commandRetries < 2
                ) {
                    commandRetries++
                    mode = MODE_NONE
                    if (error == SpeechRecognizer.ERROR_CLIENT) resetRecognizer()
                    main.postDelayed({
                        if (!appInFront() && mode == MODE_NONE && !asking) {
                            startCommandListening()
                        }
                    }, 450)
                } else {
                    commandFailed()
                }
            }
        }
    }

    override fun onDestroy() {
        stopSpeech()
        main.removeCallbacksAndMessages(null)
        removeOverlay()
        try {
            unregisterReceiver(screenReceiver)
        } catch (_: Exception) {
        }
        try {
            recognizer?.destroy()
        } catch (_: Exception) {
        }
        recognizer = null
        try {
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = null
        if (instance === this) instance = null
        super.onDestroy()
    }
}
