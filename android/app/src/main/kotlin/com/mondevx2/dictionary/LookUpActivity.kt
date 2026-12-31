package com.mondevx2.dictionary

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * "Look up in Dictionary" in the menu over selected text, and in the list of
 * apps to share text with. It has no window: the text goes to the app itself,
 * because a second copy of the app inside the other one would overwrite the
 * words that the first one saves.
 */
class LookUpActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val text = try {
            intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)
                ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)
        } catch (e: RuntimeException) {
            null // Any app can send anything here.
        }
        if (!text.isNullOrBlank()) {
            // Text selected in this app has the same menu.
            startActivity(
                MainActivity.visit(this, text.take(MOST).toString(), callingPackage != packageName),
            )
        }
        finish()
    }

    private companion object {
        /** Far more than the app shows, and little enough to pass on. */
        const val MOST = 10_000
    }
}
