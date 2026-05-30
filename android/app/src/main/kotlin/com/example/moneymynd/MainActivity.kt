package com.example.moneymynd

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.moneymynd/upi"
    private val UPI_REQUEST_CODE = 123
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "launchUpiIntent") {
                val url = call.argument<String>("url")
                if (url != null) {
                    val intent = Intent(Intent.ACTION_VIEW)
                    intent.data = Uri.parse(url)
                    
                    try {
                        pendingResult = result
                        startActivityForResult(intent, UPI_REQUEST_CODE)
                    } catch (e: android.content.ActivityNotFoundException) {
                        pendingResult = null
                        result.error("UNAVAILABLE", "No UPI app found", null)
                    }
                } else {
                    result.error("INVALID_URL", "URL is null", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == UPI_REQUEST_CODE) {
            if (data != null) {
                val response = data.getStringExtra("response")
                if (response != null) {
                    pendingResult?.success(response)
                } else {
                    pendingResult?.success("Status=FAILURE&response=null")
                }
            } else {
                pendingResult?.success("Status=FAILURE&response=cancelled")
            }
            pendingResult = null
        }
    }
}
