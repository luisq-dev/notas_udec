import 'package:flutter/material.dart';

import 'componentes.dart';
import 'controlador.dart';
import 'tema.dart';

class BotonConfiguracion extends StatelessWidget {
  const BotonConfiguracion({super.key, required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    return SizedBox.square(
      dimension: 48,
      child: Caja(
        grosor: 2,
        radio: modo.esMinimalista ? radioCapsula : null,
        sombra: modo.esMinimalista ? 0 : 4,
        child: IconButton(
          tooltip: 'Configuración',
          icon: const Icon(Icons.settings_outlined),
          color: modo.paleta.texto,
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => _PantallaConfiguracion(controlador: controlador),
            ),
          ),
        ),
      ),
    );
  }
}

class _PantallaConfiguracion extends StatelessWidget {
  const _PantallaConfiguracion({required this.controlador});

  final Controlador controlador;

  @override
  Widget build(BuildContext context) {
    final modo = TemaBrutal.modoDe(context);
    final paleta = modo.paleta;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: paleta.fondo,
        foregroundColor: paleta.texto,
        elevation: 0,
        title: const Negrita('Configuración', tamano: 22),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: controlador,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 22, 24),
            children: [
              const Negrita('Apariencia', tamano: 17),
              const SizedBox(height: 8),
              Caja(
                child: Material(
                  type: MaterialType.transparency,
                  child: RadioGroup<Apariencia>(
                    groupValue: controlador.modo.apariencia,
                    onChanged: (valor) {
                      if (valor != null) controlador.cambiarTema(valor);
                    },
                    child: Column(
                      children: [
                        for (final (valor, nombre) in const [
                          (Apariencia.claro, 'Claro'),
                          (Apariencia.oscuro, 'Oscuro'),
                          (Apariencia.adaptativo, 'Adaptativo'),
                        ])
                          RadioListTile<Apariencia>(
                            value: valor,
                            activeColor: paleta.texto,
                            title: Text(nombre),
                            subtitle: valor == Apariencia.adaptativo
                                ? const Text('Sigue la apariencia del sistema')
                                : null,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Negrita('Estilo', tamano: 17),
              const SizedBox(height: 8),
              Caja(
                child: Material(
                  type: MaterialType.transparency,
                  child: RadioGroup<bool>(
                    groupValue: controlador.modo.esMinimalista,
                    onChanged: (valor) {
                      if (valor != null) controlador.cambiarEstilo(valor);
                    },
                    child: Column(
                      children: [
                        RadioListTile<bool>(
                          value: false,
                          activeColor: paleta.texto,
                          title: const Text('Brutalista'),
                        ),
                        RadioListTile<bool>(
                          value: true,
                          activeColor: paleta.texto,
                          title: const Text('Minimalista'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (controlador.pantalla == Pantalla.notas) ...[
                const SizedBox(height: 26),
                Boton(
                  texto: 'Cerrar sesión',
                  alto: 48,
                  tamano: 15,
                  sombra: 4,
                  alPulsar: () {
                    Navigator.of(context).pop();
                    controlador.cerrarSesion();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
