# Design system — barra de estado de Omarchy (tema activo: Tokyo Night)

Tokens leídos del escritorio real, no inventados.

Fuentes leídas:

- `~/.local/state/omarchy/current/theme/colors.toml` (paleta activa)
- `~/.local/state/omarchy/current/theme/shell.toml` (superficies, barra, spacing, tipografía)
- `~/.config/omarchy/themes/aether-dark-2k/colors.toml` (tema propio alternativo)
- `~/.config/omarchy/shell.json` (layout de la barra)
- `/usr/share/omarchy/shell/Commons/Style.qml` (bar tokens, motion, spacing scale)
- `/usr/share/omarchy/shell/Ui/WidgetButton.qml` (fade, press scale, color transition)
- `hyprctl getoption decoration:rounding` → `0`; `general:gaps_out` → `0`

## Color (paleta activa)

| Token | Value | Uso |
| --- | --- | --- |
| `background` | `#1a1b26` | superficie base de barra, popups, tooltips |
| `dark_background` | `#13141c` | superficie oscurecida |
| `darker_background` | `#0e0e14` | negro más profundo del tema |
| `lighter_background` | `#24283b` | superficie elevada |
| `selection` | `#292e42` | selección de texto / relleno seleccionado |
| `muted` | `#414868` | relleno apagado |
| `foreground` | `#a9b1d6` | texto e iconos de la barra |
| `dark_foreground` | `#565f89` | icono en estado apagado / dimensión |
| `bright_foreground` | `#c0caf5` | texto máximo contraste |
| `accent` | `#7aa2f7` | acento (azul) |
| `blue` | `#7aa2f7` | igual al acento |
| `red` | `#f7768e` | `bar.active`, alerta |
| `yellow` | `#e0af68` | advertencia |
| `orange` | `#eb927b` | advertencia cálida |
| `green` | `#9ece6a` | carga / ok |
| `cyan` | `#449dab` | señal |
| `magenta` | `#ad8ee6` | acento secundario |

Paleta alternativa propia (`~/.config/omarchy/themes/aether-dark-2k/colors.toml`): `background` `#1e1e2e`, `darker_background` `#0f0f17`, `accent` `#89b4fa`, `foreground` `#cdd6f4`, `muted` `#45475a`, `green` `#a6e3a1`, `red` `#f38ba8`, `yellow` `#f9e2af`.

## Superficies y barra

| Token | Value | Uso |
| --- | --- | --- |
| `bar.background` | `#1a1b26` | fondo de la barra |
| `bar.background-alpha` | `1.0` | opacidad de fondo (`"opaque"` en shell.json) |
| `bar.text` | `#a9b1d6` | color de iconos y texto de barra |
| `bar.active` | `#f7768e` | módulos que llaman atención |
| `bar.size-horizontal` | `26` | alto de barra superior (px, base 12px) |
| `bar.size-vertical` | `28` | ancho de barra lateral |
| `bar.scale-with-font` | `true` | la barra crece con `[font] base-size` |
| `popups.background` | `#1a1b26` | superficie de flyouts |
| `popups.border` | `hyprland.active-border` (`#7aa2f7`) | borde de popups |
| `popups.border-alpha` | `1.0` | opacidad de borde |
| `tooltip.background-alpha` | `0.97` | opacidad de tooltip |
| `controls.normal-fill-alpha` | `0.04` | relleno en reposo |
| `controls.hover-cursor-fill-alpha` | `0.08` | relleno en hover |
| `controls.pressed-fill-alpha` | `0.22` | relleno presionado |
| `controls.selected-fill-alpha` | `0.18` | relleno seleccionado |
| `controls.normal-border-alpha` | `0.4` | borde en reposo |
| `controls.hover-cursor-border-alpha` | `0.25` | borde en hover |

## Bar tokens (shell)

| Token | Value | Uso |
| --- | --- | --- |
| `Style.bar.iconSlot` | `27` | ancho de slot del icono (px) |
| `Style.bar.iconCanvas` | `16` | caja óptica del icono |
| `Style.bar.iconSize` | `12` | tamaño de glifo |
| `Style.bar.statusSlot` | `21` | slot de estado |

## Tipografía

| Token | Value | Uso |
| --- | --- | --- |
| `font.base-size` | `12` | raíz rem de la escala |
| `font.caption` | `10` | leyenda (base × 0.833) |
| `font.body-small` | `11` | texto chico |
| `font.body` | `12` | cuerpo / barra |
| `font.subtitle` | `13` | subtítulo (base × 1.083) |
| `font.title` | `14` | título |
| `font.heading` | `16` | encabezado (base × 1.333) |
| `font.display` | `24` | display |
| `font.icon` | `14` | icono de panel |

Familias: el shell usa la familia del sistema del usuario (`Style.font.family` no fijada en el tema); las artboards usan stacks de sistema.

## Espaciado

| Token | Value | Uso |
| --- | --- | --- |
| `spacing.scale` | `1.0` | multiplicador global |
| `spacing.xxs` | `2` | mínimo |
| `spacing.xs` | `3` | chico |
| `spacing.sm` | `4` | separación de label |
| `spacing.md` | `6` | gap corto |
| `spacing.lg` | `8` | gap de controles |
| `spacing.xl` | `10` | padding horizontal de control |
| `spacing.xxl` | `12` | padding vertical de fila |
| `spacing.xxxl` | `14` | gap de panel |
| `spacing.huge` | `18` | padding de panel |
| `controls.control-height` | `28` | alto de control |
| `controls.popup-row-height` | `28` | alto de fila de popup |
| `controls.dropdown-width` | `240` | ancho de dropdown |
| `controls.popup-padding` | `14` | padding de popup |

## Radius

| Token | Value | Uso |
| --- | --- | --- |
| `Style.cornerRadius` | `0` | radio global, espeja `decoration:rounding` de Hyprland |

## Motion

| Token | Value | Uso |
| --- | --- | --- |
| `Style.duration(ms)` | `0` con reduced motion | toda duración del shell |
| `Style.easeOut` | `cubic-bezier(0.23, 1, 0.32, 1)` | entradas y movimiento |
| `pressScale` (barra) | `0.9` | glifo presionado en la barra |
| `pressScale` (panel) | `0.97` | botón presionado en panel |
| `dimmed` opacity | `0.45` | glifo sin contenido / atenuado |
| fade de opacidad | `140ms` | `WidgetButton` `OutCubic` |
| press + color | `160ms` | `WidgetButton` `easeOut` |
| salida de popup | `120ms` | exits más cortos que entradas |
| entrada de popup | `180ms` | escala `0.95–0.97` desde opacidad 0 |
| ping de estado | `220ms` | anillo de confirmación (propuesto en A) |
| crossfade de barra | `250ms` | cambio de tema (`Bar.qml`) |
| barra de batería | `320ms` | `OutCubic` en popup de energía |
| pulso de carga | `950ms` | `InOutSine`, ya existe en el popup de energía |

Reglas: nada supera 300 ms salvo el pulso de carga (ya existente); sin rebote; lineal sólo para movimiento constante; `prefers-reduced-motion` y `omarchy toggle animations` apagan todo.

## Componentes

- **Barra**: alto 26 px, fondo `#1a1b26` opaco, texto/iconos `#a9b1d6`, `bar.active` `#f7768e`; slot de icono 27 px; sin bordes (radio 0).
- **Bar icon button**: glifo 12 px centrado en canvas óptico de 16 px; opacidad 1, hover/click con `pressScale` 0.9; color animado 160 ms.
- **Popup card**: superficie `#1a1b26`, borde 2 px `accent` `#7aa2f7`, radio 0, padding 14 px, filas de 28 px, relleno seleccionado `#a9b1d6` al 0.08 y texto seleccionado `#7aa2f7`.
- **Tooltip**: fondo `#1a1b26` al 0.97, texto `#a9b1d6`, borde `accent`.
- **Control states**: normal (0.04 relleno, borde 0.4), hover/focus (0.08, borde 0.25), pressed (0.22), selected (0.18 relleno, borde 1.0).
