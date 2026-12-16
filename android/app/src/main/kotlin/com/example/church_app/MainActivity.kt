package com.example.church_app

import java.io.File
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "church_app/offline_teachings"
        ).setMethodCallHandler { call, result ->
            if (call.method == "storageDirectory") {
                result.success(File(noBackupFilesDir, "offline_teachings").absolutePath)
            } else {
                result.notImplemented()
            }
        }
    }
}
