package com.mondevx2.dictionary

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    /** Why the app was opened, until the Dart side asks for it. */
    private var visit: Map<String, Any?>? = null
    private var outside: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // An app that Android puts back as it was has had its visit.
        if (savedInstanceState == null) receive(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receive(intent)
        if (visit != null) outside?.invokeMethod("arrived", null)
    }

    private fun receive(intent: Intent) {
        // Opened from the recent apps, it comes with the intent of last time.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        visit = try {
            intent.getStringExtra(TEXT)
                ?.let { mapOf("text" to it, "leave" to intent.getBooleanExtra(LEAVE, false)) }
        } catch (e: RuntimeException) {
            null // Any app can send anything here.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dictionary/update").setMethodCallHandler(Updates(this))
        MethodChannel(messenger, "dictionary/widget")
            .setMethodCallHandler(WordWidget.Calls(applicationContext))
        outside = MethodChannel(messenger, "dictionary/outside").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> result.success(visit.also { visit = null })
                    "leave" -> result.success(moveTaskToBack(true))
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(messenger, "dictionary/scan")
            .setMethodCallHandler { call, result ->
                val path = call.arguments as? String
                if (call.method == "read" && path != null) {
                    readWords(path, result)
                } else {
                    result.notImplemented()
                }
            }
    }

    /**
     * Answers with the words in a picture, each with its left, top, right and
     * bottom edge as parts of the width and height.
     */
    private fun readWords(path: String, result: MethodChannel.Result) {
        val picture = try {
            InputImage.fromFilePath(applicationContext, Uri.fromFile(File(path)))
        } catch (e: IOException) {
            result.error("unreadable", e.message, null)
            return
        }
        val turned = picture.rotationDegrees % 180 != 0
        val width = (if (turned) picture.height else picture.width).toDouble()
        val height = (if (turned) picture.width else picture.height).toDouble()
        val reader = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        reader.process(picture)
            .addOnSuccessListener { text ->
                result.success(
                    text.textBlocks.flatMap { it.lines }.flatMap { it.elements }
                        .mapNotNull { word ->
                            word.boundingBox?.let {
                                listOf(
                                    word.text,
                                    it.left / width,
                                    it.top / height,
                                    it.right / width,
                                    it.bottom / height,
                                )
                            }
                        },
                )
            }
            .addOnFailureListener { result.error("unreadable", it.message, null) }
            .addOnCompleteListener { reader.close() }
    }

    companion object {
        private const val TEXT = "com.mondevx2.dictionary.TEXT"
        private const val LEAVE = "com.mondevx2.dictionary.LEAVE"

        /**
         * Opens the app, or comes back to it, to look up [text], or to review
         * if that is empty. Without one it just opens. With [leave] the person
         * returns afterwards to where they came from.
         */
        fun visit(context: Context, text: String?, leave: Boolean): Intent =
            Intent(context, MainActivity::class.java)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                .putExtra(TEXT, text)
                .putExtra(LEAVE, leave)
    }
}
