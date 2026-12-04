package org.scriptnotas.notas_udec

import android.content.Intent
import android.content.ContentValues
import android.content.ClipData
import android.app.Activity
import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.pm.PackageManager
import android.content.pm.PackageInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.ByteArrayOutputStream
import java.net.URL
import java.security.MessageDigest
import java.util.UUID
import javax.net.ssl.HttpsURLConnection

class MainActivity : FlutterActivity() {
    private val canalAcademico = "novedades_academicas"
    private var guardadoPendiente: Pair<ByteArray, MethodChannel.Result>? = null
    private val solicitudGuardarPdf = 4672
    private var permisoAvisos: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "org.scriptnotas.notas_udec/portal",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "renderizarPdf" -> renderizarPdf(call.arguments as? ByteArray, result)
                "guardarPdf" -> guardarPdf(call.argument("nombre"), call.argument("bytes"), result)
                "abrirPse" -> abrirPse(call.arguments as? String, result)
                "compartirTarjeta" -> compartirTarjeta(call.arguments as? ByteArray, result)
                "habilitarAvisos" -> habilitarAvisos(result)
                "avisosHabilitados" -> result.success(avisosHabilitados())
                "avisarCambios" -> {
                    avisarCambios(call.arguments as? Int ?: 0)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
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

    private fun avisosHabilitados(): Boolean {
        val manager = getSystemService(NotificationManager::class.java)
        return manager.areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(canalAcademico)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    private fun habilitarAvisos(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            if (permisoAvisos != null) {
                result.success(false)
                return
            }
            permisoAvisos = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4673)
            return
        }
        result.success(avisosHabilitados())
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4673) {
            permisoAvisos?.success(
                grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED && avisosHabilitados(),
            )
            permisoAvisos = null
        }
    }

    @Suppress("DEPRECATION")
    private fun avisarCambios(cantidad: Int) {
        val manager = getSystemService(NotificationManager::class.java)
        if (cantidad < 1 || !avisosHabilitados()) return
        val constructor = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(canalAcademico, "Novedades académicas", NotificationManager.IMPORTANCE_DEFAULT),
            )
            Notification.Builder(this, canalAcademico)
        } else {
            Notification.Builder(this)
        }
        val abrir = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pendiente = PendingIntent.getActivity(this, 0, abrir, PendingIntent.FLAG_IMMUTABLE)
        manager.notify(4674, constructor
            .setSmallIcon(R.drawable.ic_aviso_notas)
            .setLargeIcon(BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher))
            .setContentTitle("Notas UdeC")
            .setContentText("Tienes novedades académicas.")
            .setContentIntent(pendiente)
            .setAutoCancel(true)
            .build())
    }

    private fun compartirTarjeta(png: ByteArray?, result: MethodChannel.Result) {
        if (png == null || png.isEmpty() || png.size > 15 * 1024 * 1024) {
            result.error("tarjeta_invalida", "No se recibió la imagen de la tarjeta.", null)
            return
        }
        Thread {
            val archivo = runCatching {
                val carpeta = File(cacheDir, "tarjetas")
                val caducidad = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
                carpeta.listFiles()?.filter { it.lastModified() < caducidad }
                    ?.forEach { it.deleteRecursively() }
                val salida = File(carpeta, UUID.randomUUID().toString())
                check(salida.mkdirs())
                File(salida, "Nota-UdeC.png").apply { writeBytes(png) }
            }
            runOnUiThread {
                try {
                    val uri = FileProvider.getUriForFile(
                        this, "$packageName.actualizaciones", archivo.getOrThrow(),
                    )
                    val compartir = Intent(Intent.ACTION_SEND).apply {
                        type = "image/png"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri("Tarjeta de Notas UdeC", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(compartir, null))
                    result.success(null)
                } catch (_: Exception) {
                    result.error("compartir_tarjeta", "No se pudo abrir la opción de compartir.", null)
                }
            }
        }.start()
    }

    private fun abrirPse(enlace: String?, result: MethodChannel.Result) {
        val uri = enlace?.let(Uri::parse)
        if (uri?.scheme != "https" || uri.host != "sma.unicartagena.edu.co" ||
            uri.port != 8443 || uri.userInfo != null ||
            uri.path != "/Smaix20/vista/formPayZonaPagoPSE.jsp" ||
            uri.getQueryParameter("uuid").isNullOrEmpty()
        ) {
            result.error("enlace_pse", "El enlace de pago no es válido.", null)
            return
        }
        try {
            startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
            result.success(null)
        } catch (_: Exception) {
            result.error("navegador", "No se pudo abrir el navegador.", null)
        }
    }

    private fun guardarPdf(nombre: String?, pdf: ByteArray?, result: MethodChannel.Result) {
        if (nombre.isNullOrBlank() || pdf == null || pdf.isEmpty() || guardadoPendiente != null) {
            result.error("guardar_pdf", "No se pudo iniciar el guardado.", null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            guardarEnDescargas(nombre, pdf, result)
            return
        }
        guardadoPendiente = pdf to result
        try {
            val selector = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/pdf"
                putExtra(Intent.EXTRA_TITLE, nombre)
            }
            startActivityForResult(selector, solicitudGuardarPdf)
        } catch (_: Exception) {
            guardadoPendiente = null
            result.error("guardar_pdf", "No se pudo abrir el selector de archivos.", null)
        }
    }

    private fun guardarEnDescargas(nombre: String, pdf: ByteArray, result: MethodChannel.Result) {
        Thread {
            val escrito = runCatching {
                val datos = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, nombre)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val destino = checkNotNull(contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, datos))
                try {
                    checkNotNull(contentResolver.openOutputStream(destino)).use { it.write(pdf) }
                    datos.clear()
                    datos.put(MediaStore.MediaColumns.IS_PENDING, 0)
                    check(contentResolver.update(destino, datos, null, null) == 1)
                } catch (error: Exception) {
                    contentResolver.delete(destino, null, null)
                    throw error
                }
            }
            runOnUiThread {
                escrito.fold(
                    onSuccess = { result.success(true) },
                    onFailure = { result.error("guardar_pdf", "No se pudo guardar el PDF en Descargas.", null) },
                )
            }
        }.start()
    }

    @Deprecated("Usa el resultado del selector de documentos de Android.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != solicitudGuardarPdf) return
        val (pdf, respuesta) = guardadoPendiente ?: return
        val destino = data?.data
        if (resultCode != Activity.RESULT_OK || destino == null) {
            guardadoPendiente = null
            respuesta.success(false)
            return
        }
        Thread {
            val escrito = runCatching {
                checkNotNull(contentResolver.openOutputStream(destino)).use { it.write(pdf) }
            }
            runOnUiThread {
                guardadoPendiente = null
                escrito.fold(
                    onSuccess = { respuesta.success(true) },
                    onFailure = { respuesta.error("guardar_pdf", "No se pudo guardar el PDF.", null) },
                )
            }
        }.start()
    }

    private fun renderizarPdf(pdf: ByteArray?, result: MethodChannel.Result) {
        if (pdf == null || pdf.size > 15 * 1024 * 1024) {
            result.error("horario_invalido", "No se puede abrir el documento.", null)
            return
        }
        Thread {
            val paginas = runCatching {
                val archivo = File.createTempFile("horario-", ".pdf", cacheDir)
                try {
                    archivo.writeBytes(pdf)
                    val descriptor = ParcelFileDescriptor.open(archivo, ParcelFileDescriptor.MODE_READ_ONLY)
                    val renderer = try {
                        PdfRenderer(descriptor)
                    } catch (error: Exception) {
                        descriptor.close()
                        throw error
                    }
                    renderer.use { visor ->
                        check(visor.pageCount in 1..20)
                        List(visor.pageCount) { numero ->
                            visor.openPage(numero).use { pagina ->
                                val escala = 1800f / maxOf(pagina.width, pagina.height)
                                val bitmap = Bitmap.createBitmap(
                                    (pagina.width * escala).toInt().coerceAtLeast(1),
                                    (pagina.height * escala).toInt().coerceAtLeast(1),
                                    Bitmap.Config.ARGB_8888,
                                )
                                try {
                                    bitmap.eraseColor(Color.WHITE)
                                    val transformacion = Matrix().apply { setScale(escala, escala) }
                                    pagina.render(bitmap, null, transformacion, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                    ByteArrayOutputStream().use { salida ->
                                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, salida)
                                        salida.toByteArray()
                                    }
                                } finally {
                                    bitmap.recycle()
                                }
                            }
                        }
                    }
                } finally {
                    archivo.delete()
                }
            }
            runOnUiThread {
                paginas.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { result.error("horario_invalido", "No se pudo leer el horario.", null) },
                )
            }
        }.start()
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
