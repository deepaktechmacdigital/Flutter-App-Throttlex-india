package com.throttlexindia.throttlex_india_new

import android.os.Bundle
import com.shopify.checkoutsheetkit.CheckoutException
import com.shopify.checkoutsheetkit.DefaultCheckoutEventProcessor
import com.shopify.checkoutsheetkit.Preloading
import com.shopify.checkoutsheetkit.ShopifyCheckoutSheetKit
import com.shopify.checkoutsheetkit.lifecycleevents.CheckoutCompletedEvent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "shopify_checkout_sheet"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ShopifyCheckoutSheetKit.configure {
            it.preloading = Preloading(enabled = true)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "presentCheckout") {
                    val checkoutUrl = call.argument<String>("checkoutUrl")
                    if (checkoutUrl.isNullOrEmpty()) {
                        result.error("INVALID_URL", "Checkout URL empty hai", null)
                    } else {
                        val processor = object : DefaultCheckoutEventProcessor(this@MainActivity) {
                            override fun onCheckoutCompleted(checkoutCompletedEvent: CheckoutCompletedEvent) {
                                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
                                    .invokeMethod("onComplete", null)
                            }

                            override fun onCheckoutCanceled() {
                                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
                                    .invokeMethod("onCancel", null)
                            }

                            override fun onCheckoutFailed(error: CheckoutException) {
                                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
                                    .invokeMethod("onFail", error.message)
                            }
                        }

                        ShopifyCheckoutSheetKit.present(checkoutUrl, this@MainActivity, processor)
                        result.success(true)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}