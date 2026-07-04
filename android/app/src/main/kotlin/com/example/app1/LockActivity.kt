package com.example.app1

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.ViewGroup
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

// Builds its own UI in code — no res/layout XML, no R class involved, so
// this can never break from a namespace/applicationId mismatch.
class LockActivity : Activity() {

    private var targetPackage: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        targetPackage = intent.getStringExtra("target_package")

        val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        var savedPin = prefs.getString("flutter.lock_pin", null)
        savedPin = savedPin?.trim('"') // shared_preferences JSON-encodes string values

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(64, 64, 64, 64)
            setBackgroundColor(Color.parseColor("#121212"))
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }

        val label = TextView(this).apply {
            text = "Enter PIN to open ${targetPackage ?: "this app"}"
            setTextColor(Color.WHITE)
            textSize = 18f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 40)
        }

        val pinField = EditText(this).apply {
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_VARIATION_PASSWORD
            gravity = Gravity.CENTER
            textSize = 24f
            setTextColor(Color.WHITE)
            hint = "PIN"
            layoutParams = LinearLayout.LayoutParams(400, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = 40
            }
        }

        val submit = Button(this).apply {
            text = "Unlock"
        }

        val cancel = Button(this).apply {
            text = "Go Home"
            setPadding(0, 20, 0, 0)
        }

        submit.setOnClickListener {
            val entered = pinField.text.toString()
            if (savedPin == null || entered == savedPin) {
                targetPackage?.let { AppLockAccessibilityService.unlockedThisSession.add(it) }
                finish()
            } else {
                Toast.makeText(this, "Wrong PIN", Toast.LENGTH_SHORT).show()
                pinField.text.clear()
            }
        }

        cancel.setOnClickListener {
            goHome()
        }

        root.addView(label)
        root.addView(pinField)
        root.addView(submit)
        root.addView(cancel)
        setContentView(root)
    }

    private fun goHome() {
        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(homeIntent)
        finish()
    }

    override fun onBackPressed() {
        // Don't let back-button dismiss the lock screen without a PIN.
        goHome()
    }
}
