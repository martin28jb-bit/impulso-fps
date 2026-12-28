#!/system/bin/sh
# Botón Acción: muestra el estado y las últimas mediciones, no cambia nada.
MODDIR=${0%/*}
echo "== Impulso FPS =="
sh "$MODDIR/motor.sh" estado | awk -F'|' '
  /^@@$/ { s++; next }
  s==0 { print "  " $0 }
  s==1 && $3!="" { print "  Resolución " $3 ": " $1 }
  s==2 { l[++n]=$0 }
  END {
    print ""; print "Últimas mediciones (media / mínimo):"
    if (!n) print "  Ninguna todavía."
    for (i=(n>6 ? n-5 : 1); i<=n; i++) {
      split(l[i], c, "|")
      print "  " c[2] ": " (c[3]>0 ? c[3] " / " c[4] " FPS" : "sin datos") " [" (c[8]=="" ? "sin ajustes" : c[8]) "]"
    }
  }'
echo
echo "Para cambiar ajustes, abre la interfaz del módulo."
