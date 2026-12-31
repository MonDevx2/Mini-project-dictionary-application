package com.mondevx2.dictionary

import android.app.Activity
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import kotlin.concurrent.thread

/** Puts a new version of the app, which the Dart side downloaded, over this one. */
class Updates(private val activity: Activity) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "temporaryKey" -> result.success(ownSigners().any(::isTemporary))
            "allowed" -> result.success(
                Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                    activity.packageManager.canRequestPackageInstalls(),
            )
            "openSettings" -> open(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}"),
                ),
                result,
            )
            "openPage" -> open(Intent(Intent.ACTION_VIEW, Uri.parse(PAGE)), result)
            "install" -> {
                val apk = File(call.arguments as String)
                thread {
                    try {
                        install(apk, result)
                    } catch (e: Exception) {
                        activity.runOnUiThread { result.error("failed", e.message, null) }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun open(intent: Intent, result: MethodChannel.Result) {
        try {
            activity.startActivity(intent)
            result.success(null)
        } catch (e: ActivityNotFoundException) {
            result.error("failed", e.message, null)
        }
    }

    private fun install(apk: File, result: MethodChannel.Result) {
        // Android refuses such an update as well, but only says that it failed.
        @Suppress("DEPRECATION")
        val signers = signers(
            activity.packageManager.getPackageArchiveInfo(apk.path, PackageManager.GET_SIGNATURES),
        )
        if (signers.isNotEmpty() && signers != ownSigners()) {
            activity.runOnUiThread { result.error("otherKey", null, null) }
            return
        }

        val installer = activity.packageManager.packageInstaller
        installer.mySessions.forEach { installer.abandonSession(it.sessionId) }
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(activity.packageName)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // The user has just asked for it in the app, so Android need not ask again.
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            session.openWrite("dictionary.apk", 0, apk.length()).use { out ->
                apk.inputStream().use { it.copyTo(out) }
                session.fsync(out)
            }
            InstallReceiver.listener = { onStatus(it, result) }
            // Android adds the outcome to this intent, so it has to stay open to changes.
            val mutable =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
            val outcome = PendingIntent.getBroadcast(
                activity,
                id,
                Intent(activity, InstallReceiver::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or mutable,
            )
            session.commit(outcome.intentSender)
        }
    }

    /** What Android says about the update. After a success this app is already gone. */
    private fun onStatus(status: Intent, result: MethodChannel.Result) {
        val code = status.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        if (code == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val question = status.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
            if (question != null) activity.startActivity(question)
            return
        }
        InstallReceiver.listener = null
        when (code) {
            PackageInstaller.STATUS_SUCCESS -> result.success(null)
            PackageInstaller.STATUS_FAILURE_ABORTED -> result.error("cancelled", null, null)
            PackageInstaller.STATUS_FAILURE_CONFLICT -> result.error("otherKey", null, null)
            else -> result.error(
                "failed",
                status.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE),
                null,
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun ownSigners() = signers(
        activity.packageManager.getPackageInfo(activity.packageName, PackageManager.GET_SIGNATURES),
    )

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo?): Set<Signature> =
        info?.signatures?.toSet() ?: emptySet()

    /** Whether the key was made for one build only (see release-apk.yml). */
    private fun isTemporary(signer: Signature): Boolean {
        val certificate = CertificateFactory.getInstance("X.509")
            .generateCertificate(signer.toByteArray().inputStream()) as X509Certificate
        return certificate.subjectX500Principal.name == "CN=Dictionary temporary key"
    }

    private companion object {
        const val PAGE = "https://github.com/MonDevx2/Mini-project-dictionary-application/releases"
    }
}

/** Hears from Android how an update goes. Other apps cannot reach it. */
class InstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        listener?.invoke(intent)
    }

    companion object {
        var listener: ((Intent) -> Unit)? = null
    }
}
