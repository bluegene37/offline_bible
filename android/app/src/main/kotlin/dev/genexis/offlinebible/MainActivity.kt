package dev.genexis.offlinebible

// Gene - Dec, 8, 2026: disable widget channel and tap intent handling until widget is finished
// import android.content.Intent
// import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
// import dev.genexis.offlinebible.widget.VerseOfTheDayWidgetProvider
// import dev.genexis.offlinebible.widget.VerseWidgetStore
// import io.flutter.embedding.engine.FlutterEngine
// import io.flutter.plugin.common.MethodChannel

// Gene - Dec, 3, 2026: Add widget sync channel and tap-to-verse launch handling
// // AudioServiceActivity (rather than FlutterActivity) so media button events and
// // the playback foreground service are routed correctly while the app is in the
// // background or the screen is locked.
// class MainActivity : AudioServiceActivity()
// Gene - Dec, 8, 2026: pause widget method channel until widget is ready
// class MainActivity : AudioServiceActivity() {
//     private var widgetChannel: MethodChannel? = null
//     private var pendingWidgetRoute: Map<String, Any>? = null
//
//     override fun onCreate(savedInstanceState: Bundle?) {
//         super.onCreate(savedInstanceState)
//         pendingWidgetRoute = extractWidgetRoute(intent)
//     }
//
//     override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
//         super.configureFlutterEngine(flutterEngine)
//         val channel = MethodChannel(
//             flutterEngine.dartExecutor.binaryMessenger,
//             "dev.genexis.offlinebible/widget",
//         )
//         channel.setMethodCallHandler { call, result ->
//             when (call.method) {
//                 "syncWidgetData" -> {
//                     val payload = call.argument<String>("payload")
//                     if (payload.isNullOrBlank()) {
//                         result.success(false)
//                         return@setMethodCallHandler
//                     }
//                     VerseWidgetStore.savePayload(applicationContext, payload)
//                     VerseOfTheDayWidgetProvider.refreshAll(applicationContext)
//                     result.success(true)
//                 }
//
//                 "getInitialWidgetRoute" -> {
//                     val route = pendingWidgetRoute
//                     pendingWidgetRoute = null
//                     result.success(route)
//                 }
//
//                 else -> result.notImplemented()
//             }
//         }
//         widgetChannel = channel
//     }
//
//     override fun onNewIntent(intent: Intent) {
//         super.onNewIntent(intent)
//         setIntent(intent)
//         val route = extractWidgetRoute(intent) ?: return
//         val channel = widgetChannel
//         if (channel != null) {
//             channel.invokeMethod("onWidgetTap", route)
//         } else {
//             pendingWidgetRoute = route
//         }
//     }
//
//     private fun extractWidgetRoute(intent: Intent?): Map<String, Any>? {
//         if (intent == null) return null
//         val book = intent.getStringExtra(VerseOfTheDayWidgetProvider.EXTRA_BOOK)?.trim()
//         if (book.isNullOrEmpty()) return null
//         val chapter = intent.getIntExtra(VerseOfTheDayWidgetProvider.EXTRA_CHAPTER, 0)
//         val verse = intent.getIntExtra(VerseOfTheDayWidgetProvider.EXTRA_VERSE, 0)
//         if (chapter <= 0 || verse <= 0) return null
//         return mapOf(
//             "book" to book,
//             "chapter" to chapter,
//             "verse" to verse,
//         )
//     }
// }
class MainActivity : AudioServiceActivity()
