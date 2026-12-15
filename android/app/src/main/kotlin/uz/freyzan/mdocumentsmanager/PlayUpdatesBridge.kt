package uz.freyzan.mdocumentsmanager

import androidx.lifecycle.Lifecycle
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal class PlayUpdatesBridge(
    private val activity: MainActivity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "uz.freyzan.mdocumentsmanager/play_updates")
    private val manager = AppUpdateManagerFactory.create(activity.applicationContext)
    private val flexible = AppUpdateOptions.defaultOptions(AppUpdateType.FLEXIBLE)
    private var active = true
    private var prompted = false
    private val listener = InstallStateUpdatedListener { state ->
        if (active && state.installStatus() == InstallStatus.DOWNLOADED) {
            channel.invokeMethod("downloaded", null)
        }
    }

    init {
        manager.registerListener(listener)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> check(result)
                "install" -> manager.completeUpdate()
                    .addOnCompleteListener { task -> result.success(task.isSuccessful) }
                else -> result.notImplemented()
            }
        }
    }

    private fun check(result: MethodChannel.Result) {
        manager.appUpdateInfo.addOnCompleteListener { task ->
            if (!task.isSuccessful || !active) {
                result.success(false)
                return@addOnCompleteListener
            }

            val info = task.result
            val downloaded = info.installStatus() == InstallStatus.DOWNLOADED
            if (!downloaded && !prompted && activity.hasWindowFocus() &&
                activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED) &&
                info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE &&
                info.isUpdateTypeAllowed(flexible)
            ) {
                // Limit the prompt to once per activity, even when the user declines.
                prompted = true
                manager.startUpdateFlow(info, activity, flexible)
            }
            result.success(downloaded)
        }
    }

    fun dispose() {
        active = false
        manager.unregisterListener(listener)
        channel.setMethodCallHandler(null)
    }
}
