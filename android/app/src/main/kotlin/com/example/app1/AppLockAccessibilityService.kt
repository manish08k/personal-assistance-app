package com.example.app1

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.SharedPreferences
import android.view.accessibility.AccessibilityEvent
import org.json.JSONArray

// Runs as a system-bound service, independent of whether your Flutter
// process/app is open. Reads the locked-app list straight out of the same
// SharedPreferences file the `shared_preferences` Flutter plugin writes to,
// so no MethodChannel/running engine is required for this to work.
class AppLockAccessibilityService : AccessibilityService() {

    companion object {
        // Packages unlocked for the current session (cleared when they
        // leave foreground), so you don't get asked for the PIN every time
        // you glance back at an already-unlocked app.
        val unlockedThisSession = mutableSetOf<String>()
        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val LOCKED_KEY = "flutter.locked_apps"
    }

    private fun prefs(): SharedPreferences = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)

    private fun lockedPackages(): Set<String> {
        val raw = prefs().getString(LOCKED_KEY, null) ?: return emptySet()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { arr.getString(it) }.toSet()
        } catch (e: Exception) {
            emptySet()
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return // ignore our own app/lock screen

        val locked = lockedPackages()
        if (pkg !in locked) return
        if (pkg in unlockedThisSession) return

        val intent = Intent(this, LockActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
            putExtra("target_package", pkg)
        }
        startActivity(intent)
    }

    override fun onInterrupt() {}
}
