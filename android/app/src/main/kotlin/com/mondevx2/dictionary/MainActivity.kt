package com.mondevx2.dictionary

import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dictionary/update").setMethodCallHandler(Updates(this))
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
}
