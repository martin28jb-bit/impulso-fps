#!/system/bin/sh
# Devuelve todos los valores originales antes de borrar el módulo.
MODDIR=${0%/*}
if sh "$MODDIR/motor.sh" revertir; then
  rm -rf "${AXERONDIR:-${MODDIR%/plugins/*}}/impulso_fps_datos"
fi
