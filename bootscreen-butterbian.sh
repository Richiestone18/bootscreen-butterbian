#!/usr/bin/env bash
# bootscreen-butterbian — pantalla de arranque (Plymouth) con el logo de
# Butterbian en dorado y una barra que se llena, estilo macOS.
#
#   sudo bootscreen-butterbian --estado    qué hay ahora
#   sudo bootscreen-butterbian --probar    enseña lo que haría, sin tocar nada
#   sudo bootscreen-butterbian --si        lo instala
#   sudo bootscreen-butterbian --quitar    lo deshace y deja el arranque como estaba
#
# Repo: https://github.com/Richiestone18/bootscreen-butterbian
set -euo pipefail

VERSION="1.0.0"
NOMBRE="bootscreen-butterbian"
TEMA="butterbian"
TEMA_DIR="/usr/share/plymouth/themes/$TEMA"
ESTADO_DIR="/var/lib/$NOMBRE"
ESTADO="$ESTADO_DIR/estado"
RESPALDO_BASE="/var/backups/$NOMBRE"
REPO="Richiestone18/bootscreen-butterbian"
URL_BASE="https://raw.githubusercontent.com/$REPO/main/tema"
URL_SCRIPT="https://raw.githubusercontent.com/$REPO/main/$NOMBRE.sh"
ARCHIVOS="butterbian.plymouth butterbian.script logo.png fondo.png bar-bg.png bar-fill.png"

# sha256 de cada archivo del tema en el repo: si no coinciden, no se instala nada
declare -A HASH=(
    [butterbian.plymouth]="b68eba5fd70b72a31b2c383a7af47e3948feec1e305dcacd10532d0b045b53ae"
    [butterbian.script]="a99aa6abc5560daaa925d4ac5fec13afbfde39665c28f11974d291114c79ea39"
    [logo.png]="fce11d3de8cae943558e9f349f1462ac5e250a994579b8980c270115d280e36f"
    [fondo.png]="156561269536cc8d07f5850f12aba33a16d53bb7adb5fb910b50e46d23ee6a8b"
    [bar-bg.png]="98db7dc844fd444912f7d4de3164a352e8005ffe91dd3de6afa37212c435c1c6"
    [bar-fill.png]="4e313e90de6d5b2d6cee6bac6ada10dded881b6e6e48b6b7f99c03bf22549ad2"
)

trap 'echo "ERROR: falló en la línea $LINENO" >&2' ERR
morir() { trap - ERR; echo "ERROR: $*" >&2; exit 1; }
aviso() { echo "  $*"; }

# ---------------------------------------------------------------- argumentos
MODO="aplicar"
SIN_PREGUNTAR=false
while [ $# -gt 0 ]; do
    case "$1" in
        --estado)  MODO="estado" ;;
        --probar)  MODO="probar" ;;
        --si|-y)   SIN_PREGUNTAR=true ;;
        --quitar)  MODO="quitar" ;;
        -h|--ayuda|--help) MODO="ayuda" ;;
        *) morir "opción desconocida: $1 (usa -h)" ;;
    esac
    shift
done

if [ -f "$0" ] && [ -r "$0" ]; then CMD_BASE="sudo $0"; else CMD_BASE="curl -fsSL $URL_SCRIPT | sudo bash -s --"; fi

ayuda() {
    cat <<EOF
$NOMBRE $VERSION — pantalla de arranque con el logo de Butterbian

Uso: sudo $NOMBRE [opciones]

  --estado    muestra si Plymouth y el tema están puestos, y qué tema está activo
  --probar    enseña cada cambio sin escribir nada
  --si        instala sin preguntar (necesario con curl | bash)
  --quitar    deshace la instalación y deja el arranque como estaba
  -h          esta ayuda

Qué hace:
  1. Instala plymouth y plymouth-themes si faltan (con apt).
  2. Copia el tema butterbian: logo dorado champán, halo sobre un fondo con
     degradado y una barra de 360x10 que se llena sola hasta el 90 % y luego
     sigue el progreso real del arranque.
  3. Deja el tema como predeterminado y regenera el initramfs.
  4. Añade "splash" a GRUB y GRUB_GFXPAYLOAD_LINUX=keep, y regenera grub.cfg.

No toca nada del escritorio. Respaldos en $RESPALDO_BASE/<fecha>/
y registro para --quitar en $ESTADO
EOF
}
[ "$MODO" = "ayuda" ] && { ayuda; exit 0; }

# ---------------------------------------------------------------- root
if [ "$(id -u)" -ne 0 ]; then
    if sudo -n true 2>/dev/null; then exec sudo -n "$0" "$@"; fi
    morir "necesita root. Corre: $CMD_BASE --probar"
fi

PLYMOUTHD_CONF="/etc/plymouth/plymouthd.conf"
GRUB_DEFAULT="/etc/default/grub"
PLYMOUTH_SET="/usr/sbin/plymouth-set-default-theme"

tema_activo() { sed -n 's/^[[:space:]]*Theme[[:space:]]*=[[:space:]]*//p' "$PLYMOUTHD_CONF" 2>/dev/null | head -n1; }
tema_instalado() { [ -f "$TEMA_DIR/$TEMA.plymouth" ]; }
en_initramfs() { command -v lsinitramfs >/dev/null 2>&1 && lsinitramfs "/boot/initrd.img-$(uname -r)" 2>/dev/null | grep -q "plymouth/themes/$TEMA/"; }
tiene_splash() { grep -qE '^GRUB_CMDLINE_LINUX_DEFAULT="[^"]*\bsplash\b' "$GRUB_DEFAULT" 2>/dev/null; }

mostrar_estado() {
    echo "$NOMBRE $VERSION — estado del arranque"
    if command -v plymouthd >/dev/null 2>&1 || [ -x /usr/sbin/plymouthd ]; then
        echo "plymouth:              instalado"
    else
        echo "plymouth:              NO instalado"
    fi
    echo "tema butterbian:       $(tema_instalado && echo 'instalado' || echo 'no instalado')"
    echo "tema activo:           $(tema_activo || echo '(ninguno)')"
    echo "splash en GRUB:        $(tiene_splash && echo 'sí' || echo 'no')"
    echo "en el initramfs:       $(en_initramfs && echo 'sí' || echo 'no')"
    grep -qE '^GRUB_GFXPAYLOAD_LINUX=keep' "$GRUB_DEFAULT" 2>/dev/null \
        && echo "gfxpayload:            keep" || echo "gfxpayload:            (sin definir)"
    echo
    if tema_instalado && [ "$(tema_activo)" = "$TEMA" ] && tiene_splash; then
        echo "Resultado: todo en orden. Reinicia para verlo."
    else
        echo "Resultado: falta algo. Instálalo con: $CMD_BASE --si"
    fi
}
[ "$MODO" = "estado" ] && { mostrar_estado; exit 0; }

# ---------------------------------------------------------------- permiso
if [ "$MODO" = "aplicar" ] && ! $SIN_PREGUNTAR; then
    if [ -t 0 ]; then
        mostrar_estado
        printf '\n¿Instalo la pantalla de arranque? [s/N] '
        read -r r
        case "$r" in s|S|si|sí|y|Y) ;; *) echo "Cancelado."; exit 1 ;; esac
    else
        morir "sin terminal no puedo preguntar. Usa --si (o --probar para ver antes)"
    fi
fi

# ---------------------------------------------------------------- respaldo
TS=$(date +%Y%m%d-%H%M%S)
RESPALDO="$RESPALDO_BASE/$TS"
crear_respaldo() {
    mkdir -p "$RESPALDO"
    [ -f "$PLYMOUTHD_CONF" ] && cp -p "$PLYMOUTHD_CONF" "$RESPALDO/plymouthd.conf"
    [ -f "$GRUB_DEFAULT" ] && cp -p "$GRUB_DEFAULT" "$RESPALDO/grub-default"
    # si ya había un tema nuestro, guardarlo entero
    if tema_instalado; then mkdir -p "$RESPALDO/tema-anterior" && cp -p "$TEMA_DIR"/* "$RESPALDO/tema-anterior/" 2>/dev/null || true; fi
    printf 'tema_activo_al_instalar=%s\ntema_antes=%s\nfecha=%s\nversion=%s\n' \
        "$(tema_activo)" "$(tema_instalado && echo si || echo no)" "$TS" "$VERSION" > "$RESPALDO/origen"
    mkdir -p "$ESTADO_DIR"
    printf 'RESPALDO=%s\n' "$RESPALDO" > "$ESTADO"
    echo "Respaldo: $RESPALDO"
}

# ---------------------------------------------------------------- pasos
paso_plymouth() {
    if [ -x /usr/sbin/plymouthd ]; then
        aviso "plymouth ya está instalado"
        return 0
    fi
    if [ "$MODO" = "probar" ]; then
        aviso "instalaría plymouth y plymouth-themes (apt)"
        return 0
    fi
    aviso "instalando plymouth..."
    DEBIAN_FRONTEND=noninteractive apt-get install -y -q plymouth plymouth-themes >/dev/null \
        || morir "no pude instalar plymouth (¿sin red?)"
    aviso "plymouth instalado"
}

bajar_tema() {
    local destino="$1" archivo hash tmp
    mkdir -p "$destino"
    # si los archivos están junto al script (repo clonado), se usan esos
    local junto=""
    if [ -f "$0" ] && [ -r "$0" ]; then junto="$(dirname "$0")/tema"; fi
    for archivo in $ARCHIVOS; do
        tmp="$destino/$archivo"
        if [ -n "$junto" ] && [ -f "$junto/$archivo" ]; then
            cp -p "$junto/$archivo" "$tmp"
        else
            command -v curl >/dev/null 2>&1 || morir "necesito curl para bajar el tema"
            curl -fsSL "$URL_BASE/$archivo" -o "$tmp" || morir "no pude bajar $archivo (¿sin red?)"
        fi
        hash=$(sha256sum "$tmp" | cut -d' ' -f1)
        [ "$hash" = "${HASH[$archivo]}" ] || morir "$archivo no coincide con el esperado; no instalo nada"
    done
}

paso_tema() {
    if [ "$MODO" = "probar" ]; then
        aviso "instalaría el tema en $TEMA_DIR (logo dorado + barra de 360x10)"
        return 0
    fi
    bajar_tema "$TEMA_DIR"
    chmod 644 "$TEMA_DIR"/*
    aviso "tema instalado en $TEMA_DIR"
}

paso_plymouthd_conf() {
    if [ "$MODO" = "probar" ]; then
        aviso "pondría Theme=$TEMA en $PLYMOUTHD_CONF"
        return 0
    fi
    printf '# Tema de arranque: logo de Butterbian con barra\n[Daemon]\nTheme=%s\n' "$TEMA" > "$PLYMOUTHD_CONF"
    aviso "$PLYMOUTHD_CONF -> Theme=$TEMA"
}

paso_grub() {
    if [ ! -f "$GRUB_DEFAULT" ]; then
        aviso "no hay /etc/default/grub (¿arranca con otra cosa?); salto GRUB"
        return 0
    fi
    if [ "$MODO" = "probar" ]; then
        tiene_splash || aviso "añadiría splash a GRUB_CMDLINE_LINUX_DEFAULT"
        grep -qE '^GRUB_GFXPAYLOAD_LINUX=keep' "$GRUB_DEFAULT" || aviso "añadiría GRUB_GFXPAYLOAD_LINUX=keep"
        aviso "regeneraría el initramfs y grub.cfg"
        return 0
    fi
    if ! tiene_splash; then
        sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"$/GRUB_CMDLINE_LINUX_DEFAULT="\1 splash"/' "$GRUB_DEFAULT"
        grep -qE '^GRUB_CMDLINE_LINUX_DEFAULT="[^"]*\bsplash\b' "$GRUB_DEFAULT" || {
            printf 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"\n' >> "$GRUB_DEFAULT"; }
        aviso "GRUB: añadido splash"
    else
        aviso "GRUB ya tenía splash"
    fi
    if ! grep -qE '^GRUB_GFXPAYLOAD_LINUX=keep' "$GRUB_DEFAULT"; then
        printf 'GRUB_GFXPAYLOAD_LINUX=keep\n' >> "$GRUB_DEFAULT"
        aviso "GRUB: añadido GRUB_GFXPAYLOAD_LINUX=keep"
    fi
    if [ -x "$PLYMOUTH_SET" ]; then
        "$PLYMOUTH_SET" -R "$TEMA" >/dev/null 2>&1 || morir "plymouth-set-default-theme falló"
        aviso "tema predeterminado + initramfs regenerado"
    else
        command -v update-initramfs >/dev/null 2>&1 && update-initramfs -u >/dev/null 2>&1 || true
        aviso "initramfs regenerado"
    fi
    if command -v update-grub >/dev/null 2>&1; then
        update-grub >/dev/null 2>&1 && aviso "grub.cfg regenerado" || aviso "update-grub falló, revisa a mano"
    fi
}

# ---------------------------------------------------------------- quitar
quitar() {
    [ -f "$ESTADO" ] || morir "no hay registro de una instalación previa ($ESTADO)"
    # shellcheck disable=SC1090
    . "$ESTADO"
    [ -n "${RESPALDO:-}" ] && [ -d "$RESPALDO" ] || morir "el respaldo $RESPALDO ya no existe"
    local antes
    antes=$(sed -n 's/^tema_activo_al_instalar=//p' "$RESPALDO/origen" 2>/dev/null | head -n1)
    if [ -f "$RESPALDO/plymouthd.conf" ]; then
        cp -p "$RESPALDO/plymouthd.conf" "$PLYMOUTHD_CONF"; aviso "restaurado $PLYMOUTHD_CONF"
    fi
    if [ -f "$RESPALDO/grub-default" ]; then
        cp -p "$RESPALDO/grub-default" "$GRUB_DEFAULT"; aviso "restaurado $GRUB_DEFAULT"
    fi
    if [ -d "$RESPALDO/tema-anterior" ]; then
        cp -p "$RESPALDO/tema-anterior"/* "$TEMA_DIR"/ 2>/dev/null || true
        aviso "tema anterior restaurado"
    else
        rm -rf "$TEMA_DIR"; aviso "tema $TEMA quitado"
    fi
    if [ -n "$antes" ] && [ "$antes" != "$TEMA" ] && [ -x "$PLYMOUTH_SET" ]; then
        "$PLYMOUTH_SET" -R "$antes" >/dev/null 2>&1 || true
        aviso "tema predeterminado de vuelta a $antes"
    elif command -v update-initramfs >/dev/null 2>&1; then
        update-initramfs -u >/dev/null 2>&1 || true
    fi
    command -v update-grub >/dev/null 2>&1 && update-grub >/dev/null 2>&1 || true
    rm -f "$ESTADO"
    echo "Listo. Reinicia para ver el arranque como estaba."
}

# ---------------------------------------------------------------- ejecutar
echo "$NOMBRE $VERSION"
echo "Modo: $MODO"
echo
if [ "$MODO" = "quitar" ]; then quitar; exit 0; fi
[ "$MODO" = "aplicar" ] && crear_respaldo
paso_plymouth
paso_tema
paso_plymouthd_conf
paso_grub
echo
if [ "$MODO" = "probar" ]; then
    echo "Simulación: no se escribió nada. Para instalarlo: $CMD_BASE --si"
else
    echo "Listo. Reinicia para ver la pantalla de arranque."
    echo "Si algo no te gusta: $CMD_BASE --quitar"
fi
