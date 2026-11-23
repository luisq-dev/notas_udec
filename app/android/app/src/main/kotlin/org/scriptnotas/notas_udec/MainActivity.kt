package org.scriptnotas.notas_udec

import android.content.Intent
import android.content.pm.PackageInfo
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "org.scriptnotas.notas_udec/actualizaciones",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "version" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                "instalar" -> instalar(call.argument("url"), call.argument("sha256"), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun instalar(url: String?, sha256: String?, result: MethodChannel.Result) {
        if (url == null || !url.startsWith("https://github.com/luisq-dev/notas_udec/releases/download/") ||
            sha256 == null || !sha256.matches(Regex("[a-f0-9]{64}"))
        ) {
            result.error("release_invalida", "No se pudo verificar la publicación.", null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            try {
                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                result.success(false)
            } catch (_: Exception) {
                result.error("permiso", "Habilita la instalación de aplicaciones en Ajustes.", null)
            }
            return
        }
        Thread {
            val directorio = File(cacheDir, "actualizaciones")
            directorio.mkdirs()
            val apk = File(directorio, "notas-udec.apk")
            try {
                descargar(url, sha256, apk)
                val paquete = checkNotNull(packageManager.getPackageArchiveInfo(apk.path, 0))
                val actual = packageManager.getPackageInfo(packageName, 0)
                check(paquete.packageName == packageName && codigo(paquete) > codigo(actual))
                runOnUiThread {
                    try {
                        val uri = FileProvider.getUriForFile(this, "$packageName.actualizaciones", apk)
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        apk.delete()
                        result.error("instalador", "No se pudo abrir el instalador de Android.", null)
                    }
                }
            } catch (_: Exception) {
                apk.delete()
                runOnUiThread {
                    result.error("descarga", "No se pudo descargar o verificar la actualización.", null)
                }
            }
        }.start()
    }

    @Suppress("DEPRECATION")
    private fun codigo(paquete: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) paquete.longVersionCode
        else paquete.versionCode.toLong()

    private fun descargar(url: String, sha256: String, apk: File) {
        val conexion = URL(url).openConnection() as HttpsURLConnection
        try {
            conexion.connectTimeout = 10_000
            conexion.readTimeout = 20_000
            check(conexion.responseCode == 200)
            val huella = MessageDigest.getInstance("SHA-256")
            conexion.inputStream.use { entrada ->
                apk.outputStream().use { salida ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val leidos = entrada.read(buffer)
                        if (leidos == -1) break
                        total += leidos
                        check(total <= 150L * 1024 * 1024)
                        huella.update(buffer, 0, leidos)
                        salida.write(buffer, 0, leidos)
                    }
                }
            }
            val digest = huella.digest().joinToString("") { "%02x".format(it) }
            check(digest == sha256)
        } finally {
            conexion.disconnect()
        }
    }
}
