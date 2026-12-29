# bootscreen-butterbian

Pantalla de arranque para Debian 13 (trixie) con el **logo de Butterbian en
dorado** y una **barra que se llena**, al estilo de macOS. Es un tema de Plymouth
que se instala solo: el script deja el tema puesto, activa el splash en GRUB y
regenera el initramfs.

Sirve en cualquier Debian con GRUB, tenga o no butterdwm instalado.

## Qué queda en pantalla

- Fondo con un degradado muy oscuro y un halo dorado tenue detrás del logo.
- El logo de Butterbian en dorado champán (`#D4A24C`), centrado.
- Debajo, una barra de 360x10 px: carril gris sutil y relleno dorado. Avanza sola
  hasta el 90 % para que siempre se vea movimiento y, cuando el arranque reporta
  su progreso real, la barra lo sigue.

## Requisitos

- Debian 13 o derivado, arrancando con GRUB.
- `curl` y `apt` con red la primera vez (para bajar Plymouth si falta).
- El script se encarga del resto; no hace falta ImageMagick ni nada más.

## Instalación

### Instalar el script en el sistema

```bash
curl -fsSL https://raw.githubusercontent.com/Richiestone18/bootscreen-butterbian/main/install-bootscreen-butterbian.sh | sudo bash
```

### O correrlo sin instalarlo

```bash
curl -fsSL https://raw.githubusercontent.com/Richiestone18/bootscreen-butterbian/main/bootscreen-butterbian.sh | sudo bash -s -- --si
```

## Uso

### Ver qué hay ahora

```bash
sudo bootscreen-butterbian --estado
```

### Simular sin tocar nada

```bash
sudo bootscreen-butterbian --probar
```

### Instalar

```bash
sudo bootscreen-butterbian --si
```

### Deshacer y dejar el arranque como estaba

```bash
sudo bootscreen-butterbian --quitar
```

### Ver la ayuda

```bash
sudo bootscreen-butterbian -h
```

## Cómo usar estos scripts

- `--probar` no escribe nada: úsalo primero cuando no conozcas la máquina.
- `--si` es obligatorio con `curl | bash`, porque ahí no hay terminal para
  preguntar.
- Reinicia para ver el resultado: Plymouth solo se ve al arrancar.
- Todo lo que toca queda respaldado en `/var/backups/bootscreen-butterbian/<fecha>/`
  (`plymouthd.conf`, `grub-default` y, si había, el tema anterior completo).
- No toca nada del escritorio ni de los programas.

## Personalizar el tema

Los archivos del tema quedan en `/usr/share/plymouth/themes/butterbian/` y también
están en este repo, en `tema/`:

- `butterbian.script` — el dibujo. `logo_size` controla el tamaño del logo (150 px)
  y `bar_width`/`bar_height` el de la barra (360x10). El dorado de la barra está en
  `bar-fill.png`.
- `logo.png` — el logo dorado champán (1024x1024, fondo transparente).
- `fondo.png` — el degradado con el halo.
- `bar-bg.png` y `bar-fill.png` — el carril y el relleno.

Si cambias algo en el tema, vuelve a aplicarlo con:

```bash
sudo plymouth-set-default-theme -R butterbian
```

### Rehacer el logo desde el oficial

```bash
curl -fsSL https://butterbian.org/logo.png -o logo-oficial.png
```

```bash
python3 refacer-logo.py logo-oficial.png logo.png
```

`refacer-logo.py` está en `tema/`. Hace el flop (el PNG del sitio viene espejado y sin
voltearlo la «b» se ve como una «d») y mapea por luminancia cada pixel opaco a una
mezcla entre el dorado `#d4a24c` y el oscuro `#222b2b`: el antialias del borde queda
entre los dos colores.

NO usar `magick ... -opaque "#1c1c1c" ... -opaque "#ffffff"` con `-fuzz 0`: solo
cambia los 3 colores exactos y deja los ~1100 colores del antialias del borde
(blancos, cremas, rosados) — en la pantalla se ven como puntos blancos en el contorno.

Los PNG del tema van en 8 bits (PNG24 o PNg32 de 8-bit): el fondo en 16-bit y los
colormap se decodifican raro en Plymouth (puntos blancos en el fondo). Comprobar con
`file tema/*.png`.

## Problemas comunes

### Reinicié y sigue el arranque en texto

```bash
sudo bootscreen-butterbian --estado
```

Ese resumen dice si falta el `splash` en GRUB, si el tema no está en el initramfs o
si el tema activo no es el nuestro. Si algo falta:

```bash
sudo bootscreen-butterbian --si
```

### Quiero el arranque en texto otra vez

```bash
sudo bootscreen-butterbian --quitar
```

### La barra se queda casi vacía

Es normal que el arranque reporte su progreso tarde: el tema avanza solo hasta el
90 % y luego salta al valor real. Si el equipo arranca en menos de un segundo, se
ve poco movimiento.

## Licencia

MIT. El logo es de Butterbian (JustAGuyLinux); este repo solo lo recolorea y lo
usa para el arranque.
