package com.patzer2gm.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Ilovadan chiqilganda tizim tahlilni to'xtatib qo'ymasligi uchun. Hisobni
 * o'zi qilmaydi, faqat ilovani uyg'oq ushlaydi va borishini ko'rsatadi.
 */
class AnalysisService : Service() {
    private lateinit var wakeLock: PowerManager.WakeLock

    override fun onCreate() {
        super.onCreate()
        running = this
        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "patzer2gm:analysis")
        wakeLock.setReferenceCounted(false)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            onStop?.invoke()
            if (current == null) finish()
            return START_NOT_STICKY
        }
        // Tizim talabi: ish shu orada tugagan bo'lsa ham avval ko'rsatiladi.
        val shown = current ?: Work("", "", 0, "", "Patzer2GM")
        ServiceCompat.startForeground(
            this,
            WORK_ID,
            notification(this, shown),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            } else {
                0
            },
        )
        started = true
        if (current == null) finish() else wakeLock.acquire(WAKE_MILLIS)
        return START_NOT_STICKY
    }

    private fun update(work: Work) {
        // Yangilanish kelmay qolsa, telefon behuda uyg'oq turmaydi.
        wakeLock.acquire(WAKE_MILLIS)
        manager(this).notify(WORK_ID, notification(this, work))
    }

    private fun finish() {
        started = false
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    /** Ilova ro'yxatdan surib tashlandi: dvijok ham u bilan yopiladi. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        current = null
        finish()
    }

    override fun onDestroy() {
        if (wakeLock.isHeld) wakeLock.release()
        running = null
        started = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val CHANNEL = "analysis"
        private const val WORK_ID = 1
        private const val NOTE_ID = 2
        private const val ACTION_STOP = "com.patzer2gm.app.STOP_ANALYSIS"
        private const val WAKE_MILLIS = 5 * 60 * 1000L

        /** Bildirishnomadagi "To'xtatish" bosilganda. */
        var onStop: (() -> Unit)? = null

        private var current: Work? = null
        private var running: AnalysisService? = null
        private var started = false

        fun show(context: Context, work: Work) {
            val wasShown = current != null
            current = work
            val service = running
            if (started && service != null) return service.update(work)
            // Hali ochilmoqda.
            if (wasShown) return
            try {
                ContextCompat.startForegroundService(
                    context,
                    Intent(context, AnalysisService::class.java),
                )
            } catch (_: IllegalStateException) {
                // Tizim ruxsat bermadi: tahlil ilova uxlaguncha davom etadi.
                current = null
            }
        }

        /** Ochilib ulgurmagan bo'lsa, o'zi ko'rib yopiladi. */
        fun hide(context: Context) {
            current = null
            if (started) running?.finish()
        }

        fun note(context: Context, channel: String, title: String, text: String) {
            manager(context).notify(
                NOTE_ID,
                builder(context, channel)
                    .setContentTitle(title)
                    .setContentText(text)
                    .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                    .setAutoCancel(true)
                    .build(),
            )
        }

        fun clearNote(context: Context) = manager(context).cancel(NOTE_ID)

        private fun manager(context: Context) =
            context.getSystemService(NotificationManager::class.java)

        private fun notification(context: Context, work: Work): Notification =
            builder(context, work.channel)
                .setContentTitle(work.title)
                // Yig'ilgan bildirishnomada jarayon chizig'i matnni yashiradi, bu esa
                // sarlavha yonida doim ko'rinadi.
                .setSubText(work.text)
                .setProgress(1000, work.progress, false)
                .setOngoing(true)
                .setShowWhen(false)
                .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .addAction(
                    0,
                    work.stop,
                    PendingIntent.getService(
                        context,
                        0,
                        Intent(context, AnalysisService::class.java).setAction(ACTION_STOP),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
                .build()

        private fun builder(context: Context, channel: String): NotificationCompat.Builder {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                // Takror chaqirilsa faqat nomi yangilanadi: til almashgan bo'lishi mumkin.
                manager(context).createNotificationChannel(
                    NotificationChannel(CHANNEL, channel, NotificationManager.IMPORTANCE_LOW),
                )
            }
            return NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_analysis)
                .setColor(0xFF10392B.toInt())
                .setOnlyAlertOnce(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        context,
                        0,
                        context.packageManager.getLaunchIntentForPackage(context.packageName),
                        PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
        }
    }
}
