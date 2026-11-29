import 'package:flutter/foundation.dart';

/// Señal global: hay una pantalla de edición de captura abierta.
///
/// El mapa (MapLibre platform view) debe ocultarse mientras esté activa:
/// en Realme/ColorOS el AndroidView debajo destruye el InputConnection
/// ~200 ms después de abrir el teclado.
class EditPlaceSession {
  EditPlaceSession._();

  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);
}
