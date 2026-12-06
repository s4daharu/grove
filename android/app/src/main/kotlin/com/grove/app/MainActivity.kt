package com.grove.app

import android.app.AlarmManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.grove.app/reminder_clock",
        ).setMethodCallHandler { call, result ->
            if (call.method != "getClock") {
                result.notImplemented()
            } else {
                val alarms = getSystemService(AlarmManager::class.java)
                val exact = alarms != null &&
                    (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms())
                result.success(mapOf("zone" to TimeZone.getDefault().id, "exact" to exact))
            }
        }
    }
}
