# LetrasCine iOS — código fuente inicial

Este paquete contiene un proyecto SwiftUI para abrir en Xcode.

## Estado
- Incluye una interfaz básica.
- Incluye un servidor TCP/WebSocket básico en el puerto 19131.
- Incluye el envío de una solicitud `commandRequest` para `scriptevent lyr:test`.

## Limitaciones conocidas
- No es una IPA.
- No se ha compilado ni probado en un iPhone.
- El protocolo se reconstruyó parcialmente a partir de cadenas del APK; el intercambio completo de mensajes aún debe validarse.
- El lector WebSocket es básico y todavía necesita robustecerse (fragmentación, ping/pong, cierres y validación de respuestas).
- No incluye todavía sincronización de canciones ni Picture in Picture.
- iOS no permite una superposición arbitraria sobre Minecraft. PiP requiere una implementación compatible con las APIs de Apple y debe probarse.

Para compilar hace falta Xcode en macOS o un servicio de compilación macOS en la nube.
