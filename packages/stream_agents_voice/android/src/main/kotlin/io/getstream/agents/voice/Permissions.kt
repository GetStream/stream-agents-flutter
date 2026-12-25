package io.getstream.agents.voice

import android.content.Context
import android.content.pm.PackageManager

/** Whether the app holds [permission] now. */
internal fun Context.holds(permission: String): Boolean =
    checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

/** Whether the app's merged manifest asks for [permission]. */
@Suppress("DEPRECATION") // Its replacement is API 33.
internal fun Context.declares(permission: String): Boolean =
    packageManager
        .getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
        .requestedPermissions
        ?.contains(permission) == true
