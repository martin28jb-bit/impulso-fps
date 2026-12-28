#!/system/bin/sh
# Impulso FPS, Martin28_tech. Motor para AxManager, con permisos de ADB (sin root).
# Uso: motor.sh estado | hz N | limite on/off | escala PAQUETE VALOR | medir PAQUETE ESPERA
#      abrir PAQUETE | enlace telegram/youtube | revertir | boot
MODDIR=${0%/*}
cd "$MODDIR" || exit 1
MODDIR=$PWD

# La pantalla de AxManager puede no pasar estas variables: se deducen de la carpeta del módulo.
case $MODDIR in */plugins/*) : "${AXERONDIR:=${MODDIR%/plugins/*}}" ;; esac
[ -n "$AXERONBIN" ] || AXERONBIN=$AXERONDIR/bin
export AXERONDIR AXERONBIN

# Mismas herramientas en todos los teléfonos: el busybox que trae AxManager.
if [ -z "$IMPULSO_BB" ] && [ -x "$AXERONBIN/busybox" ]; then
  export IMPULSO_BB=1 ASH_STANDALONE=1
  exec "$AXERONBIN/busybox" sh "$MODDIR/motor.sh" "$@"
fi

# Fuera de la carpeta del módulo, para que actualizar no borre los valores originales.
DATA=${AXERONDIR:-$MODDIR}/impulso_fps_datos
mkdir -p "$DATA/escala" || exit 1
SDK=$(getprop ro.build.version.sdk)
PROP=debug.graphics.game_default_frame_rate.disabled
VENTANAS=6
SEGUNDOS=${IMPULSO_SEGUNDOS:-10}

die() { echo "error: $1"; exit 1; }
paquete() {
  echo "$1" | grep -qE '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$' || die "paquete inválido"
  pm path "$1" </dev/null >/dev/null 2>&1 || die "ese juego no está instalado"
}

# --- Pantalla ---------------------------------------------------------------

max_hz() {
  dumpsys display </dev/null 2>/dev/null | grep -oE '(fps|refreshRate|vsyncRate)[=: ]+[0-9]+' |
    grep -oE '[0-9]+$' | awk '$1>m && $1<=240 {m=$1} END {print (m ? m : 60)}'
}

restaurar_hz() {
  [ -s "$DATA/hz.orig" ] || return 0
  fallo=0
  while read -r tabla clave viejo; do
    if [ "$viejo" = null ]; then settings delete "$tabla" "$clave" </dev/null >/dev/null 2>&1
    else settings put "$tabla" "$clave" "$viejo" </dev/null >/dev/null 2>&1; fi
    [ "$(settings get "$tabla" "$clave" </dev/null 2>/dev/null)" = "$viejo" ] || fallo=1
  done < "$DATA/hz.orig"
  [ "$fallo" = 0 ] || return 1
  rm -f "$DATA/hz.orig" "$DATA/hz"
}

poner_hz() {
  if [ ! -s "$DATA/hz.orig" ]; then
    for k in "system peak_refresh_rate" "system min_refresh_rate" "secure miui_refresh_rate" "secure user_refresh_rate"; do
      v=$(settings get $k </dev/null 2>/dev/null)
      # Las claves de Xiaomi solo se tocan si el equipo ya las usa.
      case "$k" in secure*) [ -z "$v" ] || [ "$v" = null ] && continue ;; esac
      echo "$k ${v:-null}"
    done > "$DATA/hz.orig"
  fi
  while read -r tabla clave viejo; do
    settings put "$tabla" "$clave" "$1" </dev/null >/dev/null 2>&1
  done < "$DATA/hz.orig"
  if [ "$(settings get system peak_refresh_rate </dev/null 2>/dev/null)" != "$1" ]; then
    restaurar_hz
    return 1
  fi
  echo "$1" > "$DATA/hz"
}

# --- Límite de 60 FPS que Android 15 o superior puede poner a los juegos -----

poner_limite() {
  [ -f "$DATA/limite.orig" ] || getprop $PROP > "$DATA/limite.orig"
  setprop $PROP true 2>/dev/null
  if [ "$(getprop $PROP)" != true ]; then rm -f "$DATA/limite.orig"; return 1; fi
  touch "$DATA/limite"
}

restaurar_limite() {
  [ -f "$DATA/limite.orig" ] || return 0
  viejo=$(cat "$DATA/limite.orig")
  setprop $PROP "${viejo:-false}" 2>/dev/null
  [ "$(getprop $PROP)" = "${viejo:-false}" ] || return 1
  rm -f "$DATA/limite.orig" "$DATA/limite"
}

# --- Resolución del juego ----------------------------------------------------

# "cmd game" a veces falla y aun así termina con código 0: también se mira el texto.
juego() {
  salida=$(cmd game "$@" </dev/null 2>&1) || return 1
  echo "$salida" | grep -qiE 'error|exception|invalid|not of game|not supported|not found|unknown' && return 1
  return 0
}

modo_actual() {
  cmd game list-modes "$1" </dev/null 2>/dev/null | sed -n 's/.*current mode: \([a-z]*\).*/\1/p'
}

poner_escala() {
  if [ ! -f "$DATA/escala/$1" ]; then
    m=; [ "$SDK" -ge 34 ] && m=$(modo_actual "$1")
    case "$m" in performance|battery|custom) ;; *) m=standard ;; esac
    nuevo=1
  else
    m=$(cut -d' ' -f2 "$DATA/escala/$1"); nuevo=0
  fi
  if [ "$SDK" -ge 34 ]; then juego set --downscale "$2" "$1" && juego mode custom "$1"
  else juego set --mode 2 --downscale "$2" "$1" && juego mode 2 "$1"; fi
  if [ $? != 0 ]; then
    [ "$nuevo" = 1 ] && quitar_config "$1" standard
    return 1
  fi
  echo "$2 $m" > "$DATA/escala/$1"
}

quitar_config() {
  if [ "$SDK" -ge 34 ]; then juego set --downscale disable "$1"
  else juego reset "$1"; fi
  r=$?
  juego mode "$2" "$1" && return $r
}

restaurar_escala() {
  [ -f "$DATA/escala/$1" ] || return 0
  # Un juego ya desinstalado no tiene nada que restaurar.
  if pm path "$1" </dev/null >/dev/null 2>&1; then
    quitar_config "$1" "$(cut -d' ' -f2 "$DATA/escala/$1")" || return 1
  fi
  rm -f "$DATA/escala/$1"
}

# --- Medidor -----------------------------------------------------------------

temperatura() { dumpsys battery </dev/null 2>/dev/null | sed -n 's/^ *temperature: *//p' | head -n 1; }
ahora() { cut -d' ' -f1 /proc/uptime 2>/dev/null || date +%s; }
avisar() { cmd notification post -t 'Impulso FPS' impulso_fps "$1" </dev/null >/dev/null 2>&1; }

# Imprime "cuadros hz" de la capa del juego que más cuadros mostró.
# Android reparte una misma capa en varios bloques según los Hz, por eso se suman.
contar() {
  dumpsys SurfaceFlinger --timestats -dump </dev/null 2>/dev/null | awk -v p="$1" '
    /^displayRefreshRate = / { hz=$3 }
    /^layerName = /   { capa=substr($0, 13); mia=index(capa, p "/")>0 }
    /^packageName = / { if ($3==p) mia=1 }
    /^totalFrames = / { if (mia) { n[capa]+=$3; h[capa,hz]+=$3; if (h[capa,hz]>t[capa]) { t[capa]=h[capa,hz]; mejor[capa]=hz } } mia=0; }
    END { for (c in n) if (n[c]>m) { m=n[c]; g=mejor[c] } print m+0, g+0 }'
}

ajustes_de() {
  a=
  [ -f "$DATA/hz" ] && a="$a $(cat "$DATA/hz")Hz"
  [ -f "$DATA/limite" ] && a="$a sin-limite-60"
  [ -f "$DATA/escala/$1" ] && a="$a resolucion-$(cut -d' ' -f1 "$DATA/escala/$1")"
  echo "${a# }"
}

medir_fondo() {
  p=$1
  echo "$$ $p" > "$DATA/midiendo"
  trap 'dumpsys SurfaceFlinger --timestats -disable </dev/null >/dev/null 2>&1; rm -f "$DATA/midiendo"' EXIT
  trap 'exit 1' TERM INT HUP
  con=$(ajustes_de "$p")
  sleep "$2"
  avisar "Midiendo. Sigue jugando 1 minuto."
  t0=$(temperatura)
  i=0
  : > "$DATA/ventanas"
  while [ $i -lt $VENTANAS ]; do
    dumpsys SurfaceFlinger --timestats -clear -enable </dev/null >/dev/null 2>&1
    a=$(ahora); sleep "$SEGUNDOS"; c=$(contar "$p"); b=$(ahora)
    echo "$c $a $b" >> "$DATA/ventanas"
    i=$((i + 1))
  done
  # Las ventanas sin cuadros son momentos en que el juego no estaba en pantalla.
  r=$(awk '$1>0 && $4>$3 { f=$1/($4-$3); s+=f; n++; if (n==1 || f<m) m=f; z[$2]++; if (z[$2]>zz) { zz=z[$2]; g=$2 } }
    END { if (n>=3) printf "%.1f|%.1f|%d", s/n, m, g }' "$DATA/ventanas")
  rm -f "$DATA/ventanas"
  echo "$(date +%s)|$p|${r:-0|0|0}|${t0:-0}|$(temperatura)|$con" >> "$DATA/medidas"
  tail -n 60 "$DATA/medidas" > "$DATA/medidas.tmp" && mv -f "$DATA/medidas.tmp" "$DATA/medidas"
  if [ -n "$r" ]; then avisar "Listo: ${r%%|*} FPS de media. Vuelve al módulo para verlo."
  else avisar "No pude medir: el juego no estuvo en pantalla el tiempo suficiente."; fi
}

midiendo() {
  [ -f "$DATA/midiendo" ] || return 1
  kill -0 "$(cut -d' ' -f1 "$DATA/midiendo")" 2>/dev/null && return 0
  rm -f "$DATA/midiendo"; return 1
}

abrir() {
  am force-stop "$1" </dev/null >/dev/null 2>&1
  # Primero am: dentro de AxManager, monkey puede fallar porque no encuentra libmonkey_jni.so.
  act=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$1" </dev/null 2>&1 | tail -n 1)
  case $act in "$1"/*)
    salida=$(am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n "$act" </dev/null 2>&1) &&
      ! echo "$salida" | grep -qiE 'error|exception' && return 0 ;;
  esac
  monkey -p "$1" -c android.intent.category.LAUNCHER 1 </dev/null >/dev/null 2>&1
}

# -----------------------------------------------------------------------------

case "$1" in
  estado)
    echo "modelo=$(getprop ro.product.model)"
    echo "android=$(getprop ro.build.version.release)"
    echo "sdk=$SDK"
    echo "maxhz=$(max_hz)"
    echo "hz=$(cat "$DATA/hz" 2>/dev/null || echo 0)"
    if [ -f "$DATA/limite" ]; then echo "limite=1"; else echo "limite=0"; fi
    # Si ya estaba apagado antes del módulo, encender esta opción no cambia nada.
    [ -f "$DATA/limite" ] || [ "$(getprop $PROP)" != true ] || echo "limite_ya=1"
    midiendo && echo "midiendo=$(cut -d' ' -f2 "$DATA/midiendo")"
    echo @@
    pm list packages -3 </dev/null 2>/dev/null | sed 's/^package://' | tr -d '\r' | sort > "$DATA/apps.tmp"
    awk -F'|' 'NR==FNR { n[$1]=$2; next } { print $1 "|" n[$1] }' juegos.conf "$DATA/apps.tmp" | while IFS='|' read -r p n; do
      e=; [ -f "$DATA/escala/$p" ] && e=$(cut -d' ' -f1 "$DATA/escala/$p")
      echo "$p|$n|$e"
    done
    rm -f "$DATA/apps.tmp"
    echo @@
    cat "$DATA/medidas" 2>/dev/null
    exit 0 ;;
  hz)
    case "$2" in
      0) restaurar_hz || die "no pude devolver los Hz originales" ;;
      60|90|120|144|165)
        [ "$2" -le "$(max_hz)" ] || die "tu pantalla no llega a $2 Hz"
        poner_hz "$2" || die "el teléfono no dejó cambiar los Hz. En Xiaomi activa 'Depuración USB (ajustes de seguridad)' en Opciones de desarrollador" ;;
      *) die "valor inválido" ;;
    esac ;;
  limite)
    [ "$SDK" -ge 35 ] || die "ese límite solo existe desde Android 15"
    case "$2" in
      on) poner_limite || die "el teléfono no dejó quitar el límite" ;;
      off) restaurar_limite || die "no pude devolver el límite original" ;;
      *) die "valor inválido" ;;
    esac ;;
  escala)
    paquete "$2"
    [ "$SDK" -ge 33 ] || die "hace falta Android 13 o superior"
    case "$3" in
      0) restaurar_escala "$2" || die "no pude devolver la resolución original" ;;
      0.9|0.8|0.7|0.6|0.5) poner_escala "$2" "$3" || die "Android no aceptó el cambio para este juego" ;;
      *) die "valor inválido" ;;
    esac ;;
  medir)
    paquete "$2"
    case "$3" in 30|60|120|180) ;; *) [ -n "$IMPULSO_SEGUNDOS" ] || die "espera inválida" ;; esac
    midiendo && die "ya hay una medición en curso"
    abrir "$2" || echo "aviso: No pude abrir el juego. Ábrelo tú y entra a una partida: la medición ya está en marcha."
    S=; command -v setsid >/dev/null 2>&1 && S=setsid
    $S sh "$MODDIR/motor.sh" medir_fondo "$2" "$3" </dev/null >/dev/null 2>&1 &
    sleep 1 ;;
  medir_fondo) medir_fondo "$2" "$3" ; exit 0 ;;
  cancelar)
    if midiendo; then
      n=$(cut -d' ' -f1 "$DATA/midiendo")
      # Primero el grupo entero, para que tampoco quede el sleep.
      kill -- "-$n" 2>/dev/null || kill "$n" 2>/dev/null
    fi
    dumpsys SurfaceFlinger --timestats -disable </dev/null >/dev/null 2>&1
    rm -f "$DATA/midiendo" ;;
  abrir) paquete "$2"; abrir "$2" || die "no pude abrir el juego" ;;
  enlace)
    case "$2" in
      telegram) url='https://t.me/+C-UAb9bzv2IxMGMx' ;;
      youtube) url='https://youtube.com/@martin28-r' ;;
      *) die "enlace desconocido" ;;
    esac
    salida=$(am start -a android.intent.action.VIEW -d "$url" </dev/null 2>&1) && ! echo "$salida" | grep -qiE 'error|exception' ||
      die "no pude abrir el enlace: $url" ;;
  revertir)
    mal=
    restaurar_hz || mal="$mal Hz"
    restaurar_limite || mal="$mal límite"
    for f in "$DATA"/escala/*; do
      [ -f "$f" ] || continue
      restaurar_escala "${f##*/}" || mal="$mal ${f##*/}"
    done
    [ -z "$mal" ] || die "no pude restaurar:$mal" ;;
  boot)
    # Los Hz y la resolución se guardan solos; el límite de 60 vuelve en cada reinicio.
    [ -f "$DATA/limite" ] && setprop $PROP true
    [ -f "$DATA/hz" ] && poner_hz "$(cat "$DATA/hz")" ;;
  *) die "comando desconocido" ;;
esac
echo ok
