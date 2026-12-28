package com.patzer2gm.app

import android.app.Activity
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Yangiliklar bildirishnomasi: token olish va bosilganini bilish. */
class NewsChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "patzer2gm/news")

    init {
        open = this
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "launch" -> result.success(postOf(activity.intent))
                "register" -> {
                    createChannel(activity, call.argument("channel") ?: "")
                    askNotificationPermission(activity)
                    register(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Ilova ochiq turganda bildirishnoma bosildi. */
    fun onNewIntent(intent: Intent) {
        postOf(intent)?.let { channel.invokeMethod("open", it) }
    }

    fun close() {
        if (open === this) open = null
    }

    private fun register(result: MethodChannel.Result) {
        // Firebase sozlanmasdan yig'ilgan: `build.gradle.kts` ga qarang.
        if (FirebaseApp.getApps(activity).isEmpty()) return result.success(null)
        FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
            // Google xizmatlari yo'q telefonda token ham bo'lmaydi.
            result.success(if (task.isSuccessful) task.result else null)
        }
    }

    companion object {
        /** Server yuboradigan nom bilan bir xil: `server/src/push/fcm.rs`. */
        const val ID = "news"

        /** Server xabarga qo'shadigan post raqami. */
        const val POST = "post"

        /** Ochiq turgan ilovaniki. */
        @Volatile
        private var open: NewsChannel? = null

        /** Ochiq ilova o'qilmaganlar sonini yangilasin. */
        fun onArrived() {
            Handler(Looper.getMainLooper()).post {
                open?.channel?.invokeMethod("arrived", null)
            }
        }

        /**
         * Bosilgan bildirishnomaning posti. Oxirgi ilovalar ro'yxatidan
         * qaytilganda eski bosish takrorlanmasin.
         */
        private fun postOf(intent: Intent): String? =
            if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
                intent.getStringExtra(POST)
            } else {
                null
            }

        private fun createChannel(context: Context, name: String) {
            NotificationManagerCompat.from(context).createNotificationChannel(
                NotificationChannelCompat.Builder(ID, NotificationManagerCompat.IMPORTANCE_DEFAULT)
                    .setName(name)
                    .build()
            )
        }
    }
}

/**
 * Ilova yopiq bo'lsa, bildirishnomani tizimning o'zi ko'rsatadi. Ochiq
 * turganda esa xabar shu yerga keladi.
 */
class NewsService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val note = message.notification ?: return
        val post = message.data[NewsChannel.POST] ?: return
        NewsChannel.onArrived()
        val open = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .putExtra(NewsChannel.POST, post)
        val notification = NotificationCompat.Builder(this, NewsChannel.ID)
            .setSmallIcon(R.drawable.ic_analysis)
            .setContentTitle(note.title)
            .setContentText(note.body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(note.body))
            .setAutoCancel(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    this,
                    post.hashCode(),
                    open,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
            )
            .build()
        try {
            NotificationManagerCompat.from(this).notify(NewsChannel.ID, post.hashCode(), notification)
        } catch (_: SecurityException) {
            // Bildirishnomaga ruxsat berilmagan, post ilovada ko'rinadi.
        }
    }
}
