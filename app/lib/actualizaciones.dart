import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _canal = MethodChannel('org.scriptnotas.notas_udec/actualizaciones');
final _ultimaRelease = Uri.https(
  'api.github.com',
  '/repos/luisq-dev/notas_udec/releases/latest',
);

typedef Actualizacion = ({String version, Uri apk, String sha256});

List<int>? _version(String texto) {
  if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(texto)) return null;
  final partes = texto.split('.').map(int.tryParse).toList();
  return partes.nonNulls.length == 3 ? partes.nonNulls.toList() : null;
}

Actualizacion? actualizacionDesdeRelease(
  Map<String, dynamic> release,
  String instalada,
) {
  final tag = release['tag_name'];
  if (release['draft'] != false ||
      release['prerelease'] != false ||
      tag is! String ||
      !tag.startsWith('v')) {
    return null;
  }
  final version = tag.substring(1);
  final nueva = _version(version);
  final anterior = _version(instalada);
  if (nueva == null || anterior == null) return null;
  var comparacion = 0;
  for (var i = 0; i < 3 && comparacion == 0; i++) {
    comparacion = nueva[i].compareTo(anterior[i]);
  }
  if (comparacion <= 0) return null;

  final apk = Uri.https(
    'github.com',
    '/luisq-dev/notas_udec/releases/download/$tag/Notas-UdeC-$version.apk',
  );
  final assets = release['assets'];
  if (assets is! List) return null;
  for (final asset in assets.whereType<Map>()) {
    final digest = asset['digest'];
    if (asset['browser_download_url'] == apk.toString() &&
        asset['state'] == 'uploaded' &&
        digest is String &&
        RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(digest)) {
      return (version: version, apk: apk, sha256: digest.substring(7));
    }
  }
  return null;
}

Future<Actualizacion?> buscarActualizacion() async {
  final instalada = await _canal.invokeMethod<String>('version');
  if (instalada == null) return null;
  final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    return await (() async {
      final solicitud = await cliente.getUrl(_ultimaRelease);
      solicitud.followRedirects = false;
      solicitud.headers.set('Accept', 'application/vnd.github+json');
      final respuesta = await solicitud.close();
      if (respuesta.statusCode != HttpStatus.ok) return null;
      final release = jsonDecode(await utf8.decoder.bind(respuesta).join());
      return release is Map<String, dynamic>
          ? actualizacionDesdeRelease(release, instalada)
          : null;
    })().timeout(const Duration(seconds: 10));
  } finally {
    cliente.close(force: true);
  }
}

Future<void> avisarSiHayActualizacion(BuildContext context) async {
  final Actualizacion? nueva;
  try {
    nueva = await buscarActualizacion();
  } on Exception {
    // La consulta de notas también funciona sin acceso a GitHub.
    return;
  }
  if (nueva case final Actualizacion disponible when context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (_) => _DialogoActualizacion(disponible),
    );
  }
}

class _DialogoActualizacion extends StatefulWidget {
  const _DialogoActualizacion(this.nueva);

  final Actualizacion nueva;

  @override
  State<_DialogoActualizacion> createState() => _DialogoActualizacionState();
}

class _DialogoActualizacionState extends State<_DialogoActualizacion> {
  bool _descargando = false;
  String? _aviso;

  Future<void> _actualizar() async {
    setState(() {
      _descargando = true;
      _aviso = null;
    });
    String aviso;
    try {
      final instalada = await _canal.invokeMethod<bool>('instalar', {
        'url': widget.nueva.apk.toString(),
        'sha256': widget.nueva.sha256,
      });
      if (!mounted) return;
      if (instalada == true) {
        Navigator.of(context).pop();
        return;
      }
      aviso = 'Autoriza la instalación en Ajustes y vuelve a tocar Actualizar.';
    } on PlatformException catch (error) {
      aviso =
          error.message ?? 'No se pudo abrir el instalador. Intenta de nuevo.';
    }
    if (!mounted) return;
    setState(() {
      _descargando = false;
      _aviso = aviso;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_descargando,
    child: AlertDialog(
      title: const Text('Actualización disponible'),
      content: Text(
        _aviso ??
            (_descargando
                ? 'Descargando y verificando el APK…'
                : 'Notas UdeC ${widget.nueva.version} ya está disponible.'),
      ),
      actions: [
        TextButton(
          onPressed: _descargando ? null : () => Navigator.of(context).pop(),
          child: const Text('Más tarde'),
        ),
        TextButton(
          onPressed: _descargando ? null : _actualizar,
          child: const Text('Actualizar'),
        ),
      ],
    ),
  );
}
