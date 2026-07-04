package com.example.app1

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray

class AppLockNotificationListener : NotificationListenerService() {

    companion object {
        private const val PREFS_NAME = "FlutterSharedPreferences"
        // Separate key from lock_apps: you can lock an app's opening without
        // hiding its notifications, or vice versa — toggled independently
        // from the App Locker screen in the Flutter app.
        private const val NOTIF_LOCKED_KEY = "flutter.notif_locked_apps"
    }

    private fun notifLockedPackages(): Set<String> {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val raw = prefs.getString(NOTIF_LOCKED_KEY, null) ?: return emptySet()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { arr.getString(it) }.toSet()
        } catch (e: Exception) {
            emptySet()
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName in notifLockedPackages()) {
            cancelNotification(sbn.key)
        }
    }
}
