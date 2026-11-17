package com.example.aicos_mobile

import android.app.Activity
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintJob
import android.print.PrintManager
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.webkit.WebResourceError
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import kotlin.math.ceil

/** Opens Android printing, never acknowledges a physical print or calls Payments. */
class CustomerReceiptPrinter(private val activity: Activity) {
    private var loading = false
    private var job: PrintJob? = null

    fun print(html: String?, result: MethodChannel.Result) {
        val previous = job
        if (loading || (previous != null && !previous.isCompleted && !previous.isCancelled && !previous.isFailed)) {
            result.error("print_busy", "A print job is still active.", null)
            return
        }
        if (html == null || html.length > 2_000_000 || !html.startsWith("<!doctype html>")) {
            result.error("invalid_receipt", "Invalid receipt document.", null)
            return
        }
        val manager = activity.getSystemService(Activity.PRINT_SERVICE) as? PrintManager
        if (manager == null) {
            result.error("print_unavailable", "Android printing is unavailable.", null)
            return
        }
        loading = true
        val view = WebView(activity)
        view.settings.javaScriptEnabled = false
        view.settings.allowFileAccess = false
        view.settings.allowContentAccess = false
        view.settings.blockNetworkLoads = true
        val width = (80.0 / 25.4 * 96 * activity.resources.displayMetrics.density).toInt()
        view.layout(0, 0, width, 1)
        var answered = false
        fun fail() {
            if (answered) return
            answered = true
            loading = false
            view.destroy()
            result.error("print_layout_failed", "Cannot prepare receipt printing.", null)
        }
        view.webViewClient = object : WebViewClient() {
            override fun onReceivedError(webView: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame) fail()
            }
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                if (request.url.scheme == "data") null
                else WebResourceResponse("text/plain", "utf-8", ByteArrayInputStream(ByteArray(0)))

            override fun onPageFinished(webView: WebView, url: String) {
                webView.post {
                    if (answered) return@post
                    try {
                        if (webView.contentHeight <= 0) { fail(); return@post }
                        // contentHeight is in CSS pixels; margins are 3 mm per edge.
                        val height = ceil(webView.contentHeight * 1000.0 / 96 + 236).toInt().coerceIn(2000, 200000)
                        val original = webView.createPrintDocumentAdapter("AICOS K80")
                        val adapter = object : PrintDocumentAdapter() {
                            override fun onLayout(old: PrintAttributes?, new: PrintAttributes, cancellation: CancellationSignal,
                                callback: LayoutResultCallback, extras: android.os.Bundle?) =
                                original.onLayout(old, new, cancellation, callback, extras)
                            override fun onWrite(pages: Array<PageRange>, destination: ParcelFileDescriptor,
                                cancellation: CancellationSignal, callback: WriteResultCallback) =
                                original.onWrite(pages, destination, cancellation, callback)
                            override fun onStart() = original.onStart()
                            override fun onFinish() { original.onFinish(); webView.destroy() }
                        }
                        val attributes = PrintAttributes.Builder()
                            .setMediaSize(PrintAttributes.MediaSize("AICOS_K80", "K80 80 mm", 3150, height))
                            .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
                            .setColorMode(PrintAttributes.COLOR_MODE_MONOCHROME)
                            .setResolution(PrintAttributes.Resolution("K80", "203 dpi", 203, 203)).build()
                        job = manager.print("AICOS K80", adapter, attributes)
                        answered = true
                        loading = false
                        result.success("dialog_opened")
                    } catch (_: Exception) { fail() }
                }
            }
        }
        view.postDelayed({ if (!answered) fail() }, 15000)
        try { view.loadDataWithBaseURL("about:blank", html, "text/html", "utf-8", null) }
        catch (_: Exception) { fail() }
    }
}
