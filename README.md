# Impulso FPS

Módulo para AxManager, sin root, creado por **Martin28_tech**. Ajusta la pantalla y los juegos para acercarse a los FPS que el teléfono puede dar, y mide los FPS reales antes y después.

[Descargar Impulso FPS v1.2](https://github.com/martin28jb-bit/impulso-fps/raw/main/Impulso_FPS_AxManager_v1.2.zip)

## Qué hace

- Quita el límite de 60 FPS que Android 15 o superior puede poner a los juegos.
- Fija la frecuencia de la pantalla en 60, 90, 120, 144 o 165 Hz, hasta el máximo que admita el teléfono.
- Baja la resolución de cada juego por separado, entre el 90 % y el 50 %, para aliviar el trabajo del procesador gráfico.
- Mide durante un minuto los FPS reales del juego y guarda la media, el mínimo y los ajustes que estaban activos.
- Devuelve los valores originales cuando quieras.

## Qué no hace

No simula otro teléfono. Si el propio juego se limita a 60 FPS, seguirá en 60. Para eso existe [Kamaleón FPS](https://github.com/martin28jb-bit/kamaleon-fps), que sí presenta otro modelo al juego y necesita root.

## Requisitos

- AxManager instalado y activo. No funciona como módulo de Magisk.
- Android 10 o superior.
- Android 13 o superior para bajar la resolución.
- Android 15 o superior para quitar el límite de 60 FPS; en versiones anteriores ese límite no existe.

## Instalación

1. Descarga el archivo .zip y no lo descomprimas.
2. Instálalo desde AxManager, en la sección de plugins.
3. Abre el módulo. Al instalarse no cambia nada.

En Xiaomi, si no deja cambiar los Hz, activa **Depuración USB (ajustes de seguridad)** en Opciones de desarrollador.

## Cómo usarlo

1. Elige un juego y mide primero sin ajustes. Entra a una partida y sigue jugando hasta que llegue el aviso.
2. Activa un ajuste y vuelve a medir en condiciones parecidas.
3. Compara los resultados y quédate con lo que mejore tu juego.

El botón **Acción** muestra el estado y las últimas mediciones, sin cambiar nada.

## Antes de usarlo

- Más Hz gastan más batería y pueden calentar el teléfono.
- Al bajar la resolución, la imagen se ve menos nítida.
- El resultado depende del teléfono y del juego.

Al desinstalarlo desde AxManager, el módulo devuelve los valores originales.

## Contenido del repositorio

- `Impulso_FPS_AxManager_v1.2.zip`: el módulo listo para instalar.
- `modulo/`: los mismos archivos, para ver el código.

## Canales

[YouTube](https://youtube.com/@martin28-r) · [Telegram](https://t.me/+C-UAb9bzv2IxMGMx)
