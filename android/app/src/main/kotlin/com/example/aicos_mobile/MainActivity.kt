package com.example.aicos_mobile

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val printer = CustomerReceiptPrinter(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aicos/customer_receipt")
            .setMethodCallHandler { call, result ->
                if (call.method == "printK80") printer.print(call.argument<String>("html"), result)
                else result.notImplemented()
            }
    }
}
