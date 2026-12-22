# Rediseño de la interfaz (web y app): plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dar a la web y a la app el estilo «El barrio encendido», formularios en una sola pantalla y tablas que buscan, ordenan y totalizan.

**Architecture:** La web cambia sus variables CSS y suma tres piezas comunes (plano, piezas de formulario, `TablaDatos`); la app cambia su tema y suma `FormularioUnico`, `Plegable` y `Plano`. Los formularios conservan su estado, sus validaciones y sus funciones de guardado: solo cambia cómo se presentan. No hay migraciones.

**Tech Stack:** Next.js 16.4, React 19.3, CSS propio (sin Tailwind), vitest; Flutter 3.47 / Dart 3.13, Material 3, flutter_map; Supabase sin cambios.

**Spec:** `docs/superpowers/specs/2026-12-22-rediseno-interfaz-design.md`

## Global Constraints

- Rama `feat/rediseno-interfaz`. No hacer push, merge, despliegue ni reparto de APK sin permiso del usuario.
- No cambiar la base de datos, los permisos, las funciones `guardar_*` ni las reglas de validación (salvo «hoy» en hora de Colombia en la web).
- Dorado `#f5b700` con texto `#231a00` solo en la acción principal y en la sección activa del menú. Nunca dorado como texto sobre fondo claro.
- El color de sección (`data-seccion`, `colorSeccion`) solo en puntos del mapa, gráficas e indicadores numéricos.
- Títulos en «Bricolage Grotesque», resto en «Hanken Grotesk».
- Esquinas: 12 en campos y botones, 14 en tablas y tarjetas. Botones de al menos 48 de alto en celular y 42 en computador.
- Textos en español, en minúscula de oración, sin etiquetas en mayúsculas sostenidas (excepción: `TOTAL` en la tabla de la app, que una prueba exige).
- Next.js 16 tiene cambios incompatibles: leer la guía en `node_modules/next/dist/docs/` antes de usar una API de Next que no esté ya en el archivo.
- No correr `npm run test:seguridad` ni `node scripts/probar-movil.mjs`: escriben en producción.
- Nunca agregar a git `.env*`, `movil/android/key.properties`, `graphify-out/` ni `.superpowers/`.
- Los commits terminan con `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Línea base: vitest 85 pruebas en verde; `tsc` limpio; ESLint con 4 errores `react-hooks/set-state-in-effect` conocidos; `flutter analyze` con 4 avisos (termina en código 1); `flutter test` en verde.

**Comprobación web** (la usan todas las tareas web): `npx vitest run; npx tsc --noEmit; npx eslint src`

**Comprobación app** (desde `movil/`): `flutter test; flutter analyze`

## Archivos

| Archivo | Responsabilidad |
|---|---|
| `src/app/globals.css` | Colores, letra, menú, botones, formularios, tablas, ingreso |
| `src/lib/plano.ts`, `src/components/Plano.tsx` | Dibujo del barrio |
| `src/lib/fecha.ts` | «Hoy» en Colombia y fechas en texto |
| `src/lib/culto/recientes.ts`, `src/components/CasasRecientes.tsx` | Casas donde ya hubo culto |
| `src/lib/territorio.ts` | Carga de zonas y sectores para los formularios |
| `src/components/ui/Formulario.tsx` | Plegable, línea de contexto, barra de guardar, ir al primer error, zona |
| `src/components/ui/UbicacionCasa.tsx` | Mapa, GPS y casa detectada |
| `src/lib/tabla.ts`, `src/components/ui/TablaDatos.tsx` | Orden, búsqueda y tabla común |
| `movil/lib/ui/plano.dart` | Dibujo del barrio |
| `movil/lib/ui/formulario.dart` | `FormularioUnico`, `Plegable`, `LineaContexto`, `CasasRecientes` (reemplaza `pasos.dart`) |
| `movil/lib/pantallas/registrar.dart` | Las cuatro opciones de registro |

---

## Parte 1: estilo, ingreso y menú

### Task 1: Estilo base y menú de la web

**Files:**
- Modify: `src/app/globals.css`, `src/app/layout.tsx`, `src/components/Navegacion.tsx`, `src/lib/secciones.ts`
- Delete: `src/lib/secciones.test.ts`
- Modify (un solo dorado por pantalla): `src/components/hogares/DetalleHogar.tsx:176`, `src/components/personas/DetallePersona.tsx:127`, `src/app/(app)/bis/ninos/[id]/page.tsx:142`, `src/app/(app)/informes/page.tsx:198`, `src/app/(app)/cultos/[id]/page.tsx:110-111`

**Interfaces:**
- Produces: variables CSS `--noche-texto`, `--azul`, `--suave`, `--fila`, `--letra-titulo`; clases `.boton` (dorado), `.boton.secundario`, `.boton.peligro`, `.boton.fantasma`. `Seccion` sigue exportado en `@/lib/secciones`; `seccionDe` deja de existir.

- [ ] **Step 1: Letras en `src/app/layout.tsx`**

```tsx
import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, Hanken_Grotesk } from "next/font/google";
import "./globals.css";

const letra = Hanken_Grotesk({ subsets: ["latin"], variable: "--letra", display: "swap" });
const titulo = Bricolage_Grotesque({ subsets: ["latin"], variable: "--letra-titulo", display: "swap" });

export const metadata: Metadata = {
  title: "Evangelismo IPUC Dangond",
  description: "Reportes, mapa y estadísticas de evangelismo de IPUC Barrio Dangond",
};

export const viewport: Viewport = { themeColor: "#0f1f4d" };

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="es" className={`${letra.variable} ${titulo.variable}`}>
      <body>{children}</body>
    </html>
  );
}
```

- [ ] **Step 2: Variables en `globals.css`**

En `:root`, cambiar o agregar estas variables y dejar las demás como están:

```css
  --navy: #0f1f4d;
  --navy-2: #162961;
  --noche-texto: #b9c5e8;
  --oro: #f5b700;
  --oro-texto: #231a00;
  --azul: #1d3a86;

  --fondo: #eef1f7;
  --superficie-tenue: #f5f7fb;
  --suave: #e6ebf8;
  --fila: #fff8e1;
  --texto: #121c3d;
  --texto-secundario: #37446a;
  --tenue: #5b6685;
  --linea: #e0e5f0;
  --linea-fuerte: #bcc5da;

  --marca: var(--azul);
  --marca-clara: color-mix(in srgb, var(--marca) 70%, var(--superficie));
  --marca-fondo: color-mix(in srgb, var(--marca) 10%, var(--superficie));
  --marca-borde: color-mix(in srgb, var(--marca) 30%, var(--superficie));
  --marca-texto: #ffffff;
  --marca-sombra: none;
  --radio-sm: 12px;
```

En `[data-seccion] { … }` borrar la línea `--marca-sombra`. En `:root` del modo oscuro, cambiar o agregar:

```css
    --navy: #0b173b;
    --azul: #a9c1ff;
    --fondo: #0a1433;
    --superficie: #121d42;
    --superficie-solida: #121d42;
    --superficie-pura: #121d42;
    --superficie-elevada: #1a2750;
    --superficie-tenue: #0e1839;
    --suave: #1c2a5a;
    --fila: #232d52;
    --marca-texto: #0a1433;
    --tenue: #97a4c8;
```

- [ ] **Step 3: Letra, títulos y movimiento reducido en `globals.css`**

En `html, body`, la línea `font-family` queda `font-family: var(--letra), system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;`. La regla `h1, h2, h3 { … }` queda:

```css
h1, h2, h3 { font-family: var(--letra-titulo), var(--letra), sans-serif; font-weight: 700; letter-spacing: -0.015em; color: var(--texto); }
```

Después de la regla `:focus-visible`:

```css
.solo-lector { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation-duration: 0.01ms !important; transition-duration: 0.01ms !important; }
}
```

- [ ] **Step 4: Menú en `globals.css`**

Reemplazar las reglas del mismo selector por estas:

```css
.superior {
  position: fixed; top: 0; left: 0; right: 0; z-index: 50; height: var(--alto-superior);
  display: flex; align-items: center; gap: 12px; padding: 0 16px; background: var(--navy); color: #fff;
}
.superior-miga { color: var(--noche-texto); font-size: 0.9rem; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.superior-miga b { color: #fff; }
.superior-cuenta { margin-left: auto; display: flex; align-items: center; gap: 8px; color: #fff; }
.avatar { width: 34px; height: 34px; border-radius: 50%; flex-shrink: 0; display: inline-grid; place-items: center; font-weight: 700; font-size: 0.78rem; color: #fff; background: var(--navy-2); }
.avatar-propio { background: #fff; color: #0f1f4d; }

.inferior-registrar .nav-icono {
  width: 52px; height: 52px; margin-top: -24px; border-radius: 50%; display: grid; place-items: center;
  background: var(--oro); color: var(--oro-texto); border: 4px solid var(--superficie);
}
.mosaico {
  min-height: 92px; border-radius: 14px; padding: 14px; display: flex; flex-direction: column; justify-content: space-between; gap: 10px;
  color: var(--texto); font-weight: 700; background: var(--superficie-tenue); border: 1px solid var(--linea);
}
.mosaico:hover { text-decoration: none; border-color: var(--marca); }
.mosaico .nav-icono { width: 38px; height: 38px; border-radius: 12px; display: grid; place-items: center; background: var(--suave); color: var(--marca); }
```

Borrar `.mosaico::after` y `.avatar-oro`. Dentro de `@media (min-width: 960px)`, `.lateral` lleva `background: var(--navy); color: var(--noche-texto);`, `.lateral-marca b` lleva además `font-family: var(--letra-titulo), sans-serif;`, `.lateral-marca small` cambia su color a `var(--noche-texto)`, y los enlaces quedan:

```css
  .lateral-enlace {
    display: flex; align-items: center; gap: 11px; min-height: 42px; padding: 6px 12px; margin-bottom: 2px; border-radius: 12px;
    color: var(--noche-texto); font-weight: 600; font-size: 0.94rem;
  }
  .lateral-enlace:hover { background: var(--navy-2); color: #fff; text-decoration: none; }
  .lateral-enlace .nav-icono { display: grid; place-items: center; flex-shrink: 0; }
  .lateral-enlace[aria-current="page"], .lateral-enlace[aria-current="page"]:hover { background: var(--oro); color: var(--oro-texto); }
```

Borrar `.lateral-enlace[aria-current="page"] .nav-icono`. `.lateral-titulo` queda (sin mayúsculas sostenidas):

```css
.lateral-titulo { font-size: 0.8rem; font-weight: 600; color: #8b9bc9; padding: 16px 12px 6px; }
```

- [ ] **Step 5: Botones en `globals.css`**

Reemplazar todo el bloque «Botones»:

```css
.boton {
  min-height: 42px; padding: 0 18px; border-radius: var(--radio-sm); border: 1.5px solid transparent;
  background: var(--oro); color: var(--oro-texto); font: inherit; font-size: 0.94rem; font-weight: 700;
  display: inline-flex; align-items: center; justify-content: center; gap: 8px; cursor: pointer;
  text-decoration: none; white-space: nowrap; user-select: none; transition: background 0.15s, border-color 0.15s, color 0.15s;
}
.boton:hover:not(:disabled) { background: #ffc933; text-decoration: none; }
.boton:active:not(:disabled) { background: #dba400; }
.boton:disabled { opacity: 0.55; cursor: not-allowed; }
.boton.secundario { background: var(--superficie); color: var(--azul); border-color: var(--azul); }
.boton.secundario:hover:not(:disabled) { background: var(--suave); }
.boton.peligro { background: var(--superficie); color: var(--peligro); border-color: var(--peligro); }
.boton.peligro:hover:not(:disabled) { background: #dc2626; border-color: #dc2626; color: #fff; }
.boton.fantasma { background: transparent; color: var(--texto-secundario); }
.boton.fantasma:hover:not(:disabled) { background: var(--suave); }
.boton.icono-solo { padding: 0; width: 42px; }
.boton.grande { min-height: 50px; font-size: 1rem; padding: 0 24px; }
@media (max-width: 959px) { .boton { min-height: 48px; } }
```

Cambiar `color: #fff` por `color: var(--marca-texto)` en `.paso-numero`, y `border: solid #fff` por `border: solid var(--marca-texto)` en `.casilla input[type="checkbox"]:checked::before` (en modo oscuro el azul es claro). `thead th` pierde `text-transform` y `letter-spacing`, y lleva `font-size: 0.84rem; font-weight: 600; background: var(--superficie)`. `tbody tr:hover` lleva `background: var(--fila)`. Borrar `tbody tr:nth-child(even)`. `.mapa-titulo` pierde `text-transform` y `letter-spacing` y lleva `font-size: 0.8rem`. `.tarjeta` lleva `box-shadow: none`.

- [ ] **Step 6: `Navegacion.tsx` sin color de sección**

1. Quitar el campo `seccion` del tipo `Enlace` y de todas las listas (`sed -i 's/, seccion: "[a-z]*"//' src/components/Navegacion.tsx`).
2. Quitar los tres `data-seccion={…}` / `data-seccion="admin"`.
3. Quitar `<MarcaSeccion …/>`, la función `MarcaSeccion` y la importación de `@/lib/secciones`.
4. Cambiar las dos clases `avatar avatar-oro` por `avatar avatar-propio`.

`src/lib/secciones.ts` queda así, y se borra su prueba (`git rm src/lib/secciones.test.ts`):

```ts
// Color de los indicadores numéricos de cada sección (ver globals.css, [data-seccion]).
export type Seccion = "evangelismo" | "cultos" | "vis" | "amigos" | "casos" | "informes" | "admin";
```

- [ ] **Step 7: Un solo botón dorado por pantalla**

- `DetalleHogar.tsx:176`, `DetallePersona.tsx:127`, `bis/ninos/[id]/page.tsx:142` («Registrar visita»): `className="boton secundario"`.
- `informes/page.tsx:198`: `className="boton secundario"` y `style={{ width: "100%" }}` (sin degradado).
- `cultos/[id]/page.tsx:110-111`: quitar `data-seccion`.

- [ ] **Step 8: Comprobar**

Run: `npx vitest run; npx tsc --noEmit; npx eslint src; grep -rn "avatar-oro\|seccionDe\|Plus Jakarta" src`
Expected: vitest en verde con 83 pruebas (se borraron 2), `tsc` limpio, ESLint con los 4 errores conocidos, `grep` sin resultados.

- [ ] **Step 9: Commit**

```bash
git add -A src
git commit -m "feat(web): estilo azul noche y dorado, letras nuevas y menú" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 2: Plano del barrio e ingreso de la web

**Files:**
- Create: `src/lib/plano.ts`, `src/lib/plano.test.ts`, `src/components/Plano.tsx`
- Modify: `src/app/ingreso/page.tsx` (completo), `src/app/globals.css` (bloque «Ingreso»)

**Interfaces:**
- Produces: `planoNocturno(): { manzanas: string; apagadas: string; encendidas: string }` (atributos `d` de SVG); `<Plano className?: string />`.

- [ ] **Step 1: Prueba que falla, `src/lib/plano.test.ts`**

```ts
import { describe, expect, it } from "vitest";
import { planoNocturno } from "./plano";

const figuras = (d: string) => d.split("M").length - 1;

describe("planoNocturno", () => {
  it("dibuja siempre el mismo barrio: 88 manzanas y 125 de 880 casas encendidas", () => {
    const p = planoNocturno();
    expect([figuras(p.manzanas), figuras(p.apagadas), figuras(p.encendidas)]).toEqual([88, 755, 125]);
    expect(planoNocturno()).toEqual(p);
  });
});
```

- [ ] **Step 2: Ver que falla**

Run: `npx vitest run src/lib/plano.test.ts`
Expected: FAIL, no existe `./plano`.

- [ ] **Step 3: `src/lib/plano.ts`**

```ts
// Plano de un barrio de noche con algunas casas encendidas. Es un dibujo: no usa casas ni datos reales.
// La app dibuja el mismo (movil/lib/ui/plano.dart); el azar es fijo para que servidor y navegador coincidan.
export function planoNocturno() {
  let k = 7;
  const azar = () => (k = (k * 16807) % 2147483647) / 2147483647;
  const caja = (x: number, y: number, ancho: number, alto: number) => `M${x} ${y}h${ancho}v${alto}h-${ancho}z`;
  let manzanas = "", apagadas = "", encendidas = "";
  for (let y = -120; y < 700; y += 78) {
    for (let x = -120; x < 740; x += 122) {
      manzanas += caja(x, y, 106, 62);
      for (let i = 0; i < 5; i++) {
        for (let j = 0; j < 2; j++) {
          const casa = caja(x + 6 + i * 19.5, y + 7 + j * 26, 15, 21);
          if (azar() < 0.13) encendidas += casa; else apagadas += casa;
        }
      }
    }
  }
  return { manzanas, apagadas, encendidas };
}
```

- [ ] **Step 4: Ver que pasa**

Run: `npx vitest run src/lib/plano.test.ts`
Expected: PASS

- [ ] **Step 5: `src/components/Plano.tsx`**

```tsx
import { planoNocturno } from "@/lib/plano";

const plano = planoNocturno();

/** Fondo decorativo del barrio encendido. */
export default function Plano({ className }: { className?: string }) {
  return (
    <svg className={className} viewBox="0 0 600 560" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
      <rect width="600" height="560" fill="#0f1f4d" />
      <g transform="rotate(-14 300 280)">
        <path d={plano.manzanas} fill="#162961" fillOpacity=".5" />
        <path d={plano.apagadas} fill="#233a80" />
        <path d={plano.encendidas} fill="#f5b700" />
      </g>
    </svg>
  );
}
```

- [ ] **Step 6: `src/app/ingreso/page.tsx` completo**

```tsx
"use client";
import Image from "next/image";
import { useState, type FormEvent } from "react";
import { AlertCircle } from "lucide-react";
import Plano from "@/components/Plano";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { aCorreo } from "@/lib/usuarios";

export default function Ingreso() {
  const [usuario, setUsuario] = useState("");
  const [password, setPassword] = useState("");
  const [mostrarClave, setMostrarClave] = useState(false);
  const [error, setError] = useState("");
  const [enviando, setEnviando] = useState(false);

  async function entrar(e: FormEvent) {
    e.preventDefault();
    setEnviando(true);
    setError("");
    const { error: fallo } = await crearClienteNavegador().auth.signInWithPassword({ email: aCorreo(usuario), password });
    if (fallo) {
      setError("Usuario o contraseña incorrectos");
      setEnviando(false);
      return;
    }
    window.location.assign("/mapa");
  }

  return (
    <main className="ingreso">
      <Plano className="ingreso-plano" />
      <p className="ingreso-lema">Cada casa con culto enciende el barrio.</p>
      <div className="ingreso-tarjeta">
        <Image src="/logo-ipuc.png" alt="Logo de la Iglesia Pentecostal Unida de Colombia" width={116} height={82} priority unoptimized />
        <h1>Evangelismo IPUC Barrio Dangond</h1>
        <form className="pila" onSubmit={entrar}>
          <label className="campo">
            <span>Usuario</span>
            <input name="usuario" type="text" autoCapitalize="none" autoCorrect="off" spellCheck={false} autoComplete="username" required
              value={usuario} onChange={(e) => setUsuario(e.target.value)} />
          </label>
          <div className="campo">
            <label htmlFor="clave">Contraseña</label>
            <div className="ingreso-clave">
              <input id="clave" name="clave" type={mostrarClave ? "text" : "password"} autoComplete="current-password" required
                value={password} onChange={(e) => setPassword(e.target.value)} />
              <button type="button" aria-pressed={mostrarClave} onClick={() => setMostrarClave(!mostrarClave)}>{mostrarClave ? "Ocultar" : "Mostrar"}</button>
            </div>
          </div>
          {error && <p className="aviso aviso-peligro" role="alert"><AlertCircle size={18} /><span>{error}</span></p>}
          <button className="boton grande" disabled={enviando}>{enviando ? "Entrando..." : "Iniciar sesión"}</button>
        </form>
      </div>
    </main>
  );
}
```

- [ ] **Step 7: Bloque «Ingreso» de `globals.css`**

Borrar todas las reglas `.ingreso-*` actuales y poner:

```css
.ingreso {
  position: relative; min-height: 100dvh; background: #0f1f4d; overflow: hidden; padding: 28px;
  display: grid; grid-template-columns: 1fr minmax(0, 360px); gap: 28px; align-items: center;
}
.ingreso-plano { position: absolute; inset: 0; width: 100%; height: 100%; }
.ingreso-lema {
  position: relative; align-self: end; max-width: 11em; color: #fff; text-shadow: 0 0 22px #0f1f4d, 0 0 8px #0f1f4d;
  font-family: var(--letra-titulo), sans-serif; font-size: clamp(1.5rem, 3vw, 2.3rem); font-weight: 600; line-height: 1.12; letter-spacing: -0.01em;
}
.ingreso-tarjeta { position: relative; background: var(--superficie); border-radius: 18px; padding: 30px; box-shadow: 0 24px 50px -16px rgba(0, 0, 0, 0.6); margin-right: clamp(0px, 5vw, 80px); }
.ingreso-tarjeta img { background: #fff; border-radius: 10px; height: 82px; width: auto; }
.ingreso-tarjeta h1 { display: block; font-size: 1.5rem; margin: 14px 0 20px; }
.ingreso-tarjeta .campo > label { font-weight: 700; font-size: 0.84rem; color: var(--texto-secundario); }
.ingreso-clave { position: relative; }
.ingreso-clave input { padding-right: 92px; }
.ingreso-clave button { position: absolute; right: 2px; top: 2px; bottom: 2px; padding: 0 14px; border: 0; background: none; color: var(--azul); font: inherit; font-weight: 700; cursor: pointer; border-radius: 10px; }
.aviso-peligro { background: var(--peligro-fondo); border-color: var(--peligro-borde); color: var(--peligro-texto); }
@media (max-width: 760px) {
  .ingreso { grid-template-columns: minmax(0, 400px); justify-content: center; align-content: center; padding: 20px; }
  .ingreso-tarjeta { order: 1; margin: 0; }
  .ingreso-lema { order: 2; font-size: 1.35rem; justify-self: start; }
}
```

- [ ] **Step 8: Comprobar con la vista real**

Run: comprobación web. Luego `npm run dev` en segundo plano y dos capturas de `http://localhost:3000/ingreso` con Edge sin ventana (`msedge --headless --screenshot=<scratchpad>\ingreso.png --window-size=1280,800 …` y `--window-size=500,850`). Abrir las dos imágenes: la tarjeta a la derecha y la frase abajo a la izquierda en la ancha; tarjeta centrada y frase debajo en la angosta; ninguna se tapa. Detener el servidor iniciado.
Expected: vitest 84 en verde.

- [ ] **Step 9: Commit**

```bash
git add -A src
git commit -m "feat(web): ingreso con el plano del barrio encendido" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 3: Tema, letras y botón Registrar en la app

**Files:**
- Create: `movil/assets/letras/BricolageGrotesque.ttf`, `movil/assets/letras/HankenGrotesk.ttf`, `movil/assets/letras/LICENCIA-Bricolage.txt`, `movil/assets/letras/LICENCIA-Hanken.txt`, `movil/lib/pantallas/registrar.dart`, `movil/test/principal_test.dart`
- Modify: `movil/pubspec.yaml`, `movil/lib/main.dart:33-34`, `movil/lib/ui/tema.dart`, `movil/lib/ui/campos.dart` (`BotonUbicacion`, `avisar`), `movil/lib/pantallas/{principal,inicio,registros,detalle,ninos}.dart`

**Interfaces:**
- Produces: `temaIpuc({Color? acento, Brightness brillo})`; `Colores.azul`, `Colores.suave`, `Colores.oroTexto`, `Colores.nocheTexto`; `letraTitulo`; `opcionesRegistro`, `Future<void> abrirRegistrar(BuildContext, Sesion)`; `BarraPrincipal({required int actual, required ValueChanged<int> alElegir, required VoidCallback alRegistrar})`.
- `ConSeccion` sigue existiendo hasta la Task 9, solo para los formularios viejos.

- [ ] **Step 1: Letras**

```bash
cd movil && mkdir -p assets/letras
B=https://raw.githubusercontent.com/google/fonts/main/ofl
curl -fsSL -o assets/letras/BricolageGrotesque.ttf "$B/bricolagegrotesque/BricolageGrotesque%5Bopsz,wdth,wght%5D.ttf"
curl -fsSL -o assets/letras/HankenGrotesk.ttf "$B/hankengrotesk/HankenGrotesk%5Bwght%5D.ttf"
curl -fsSL -o assets/letras/LICENCIA-Bricolage.txt "$B/bricolagegrotesque/OFL.txt"
curl -fsSL -o assets/letras/LICENCIA-Hanken.txt "$B/hankengrotesk/OFL.txt"
ls -l assets/letras
```

Expected: 408496 y 132892 bytes los `.ttf`. Son letras variables: en Flutter 3.47 `FontWeight` mueve su eje de grosor, así que basta un archivo por familia.

En `pubspec.yaml`, bajo `flutter:`:

```yaml
  assets:
    - assets/logo-ipuc.png
    - assets/letras/LICENCIA-Bricolage.txt
    - assets/letras/LICENCIA-Hanken.txt
  fonts:
    - family: HankenGrotesk
      fonts:
        - asset: assets/letras/HankenGrotesk.ttf
    - family: BricolageGrotesque
      fonts:
        - asset: assets/letras/BricolageGrotesque.ttf
```

- [ ] **Step 2: Prueba que falla, `movil/test/principal_test.dart`**

```dart
import 'package:evangelismo_ipuc/pantallas/principal.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Registrar abre las opciones sin cambiar de pestaña; las demás cambian', (t) async {
    final elegidas = <int>[];
    var registrar = 0;
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: Scaffold(bottomNavigationBar: BarraPrincipal(actual: 2, alElegir: elegidas.add, alRegistrar: () => registrar++)),
    ));
    await t.tap(find.text('Registrar'));
    expect(registrar, 1);
    expect(elegidas, isEmpty);
    await t.tap(find.text('Mapa'));
    await t.tap(find.text('BIS niños'));
    expect(elegidas, [1, 3]);
    // La pestaña 2 (Registros) es el cuarto lugar de la barra, después de Registrar.
    expect(t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
  });

  testWidgets('la barra cabe en un celular angosto con letra grande', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 700), textScaler: TextScaler.linear(1.3)),
        child: Scaffold(bottomNavigationBar: BarraPrincipal(actual: 0, alElegir: (_) {}, alRegistrar: () {})),
      ),
    ));
    expect(t.takeException(), isNull);
  });
}
```

- [ ] **Step 3: Ver que falla**

Run: `flutter test test/principal_test.dart`
Expected: FAIL, `BarraPrincipal` no existe.

- [ ] **Step 4: `movil/lib/ui/tema.dart`**

En `Colores`, cambiar `navy`, `navy2`, `fondo`, `linea`, `tenue`, `texto` y agregar los nuevos:

```dart
  static const navy = Color(0xFF0F1F4D);
  static const navy2 = Color(0xFF162961);
  static const nocheTexto = Color(0xFFB9C5E8);
  static const oro = Color(0xFFF5B700);
  static const oroTexto = Color(0xFF231A00);
  static const azul = Color(0xFF1D3A86);
  static const suave = Color(0xFFE6EBF8);
  static const fondo = Color(0xFFEEF1F7);
  static const linea = Color(0xFFE0E5F0);
  static const lineaFuerte = Color(0xFFBCC5DA);
  static const tenue = Color(0xFF5B6685);
  static const texto = Color(0xFF121C3D);
```

Reemplazar `temaIpuc` y `ConSeccion`:

```dart
const letraTitulo = 'BricolageGrotesque';

/// Tema de la app: azul noche en las barras, dorado en la acción principal (FilledButton) y azul en lo demás.
ThemeData temaIpuc({Color? acento, Brightness brillo = Brightness.light}) {
  final oscuro = brillo == Brightness.dark;
  final azul = acento ?? (oscuro ? const Color(0xFFA9C1FF) : Colores.azul);
  final superficie = oscuro ? const Color(0xFF121D42) : Colors.white;
  final texto = oscuro ? const Color(0xFFEEF2FB) : Colores.texto;
  final esquema = ColorScheme.fromSeed(
    seedColor: Colores.azul,
    brightness: brillo,
    primary: azul,
    onPrimary: oscuro ? const Color(0xFF0A1433) : Colors.white,
    secondaryContainer: oscuro ? const Color(0xFF1C2A5A) : Colores.suave,
    onSecondaryContainer: oscuro ? const Color(0xFFEEF2FB) : Colores.azul,
    surface: superficie,
    onSurface: texto,
    error: oscuro ? const Color(0xFFF87171) : Colores.peligro,
  );
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final borde = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: oscuro ? Colors.white24 : Colores.lineaFuerte, width: 1.5));
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'HankenGrotesk',
    colorScheme: esquema,
    scaffoldBackgroundColor: oscuro ? const Color(0xFF0A1433) : Colores.fondo,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colores.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: letraTitulo, fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colores.navy,
      indicatorColor: Colores.oro,
      height: 72,
      iconTheme: WidgetStateProperty.resolveWith((e) => IconThemeData(color: e.contains(WidgetState.selected) ? Colores.oroTexto : Colores.nocheTexto)),
      labelTextStyle: WidgetStateProperty.resolveWith((e) => TextStyle(
          fontFamily: 'HankenGrotesk', fontSize: 12, fontWeight: FontWeight.w600, color: e.contains(WidgetState.selected) ? Colors.white : Colores.nocheTexto)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: superficie,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: oscuro ? Colors.white12 : Colores.linea)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: superficie,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: borde,
      enabledBorder: borde,
      focusedBorder: borde.copyWith(borderSide: BorderSide(color: azul, width: 2)),
      errorBorder: borde.copyWith(borderSide: BorderSide(color: esquema.error, width: 1.5)),
      focusedErrorBorder: borde.copyWith(borderSide: BorderSide(color: esquema.error, width: 2)),
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colores.oro,
        foregroundColor: Colores.oroTexto,
        minimumSize: const Size.fromHeight(50),
        shape: forma,
        textStyle: const TextStyle(fontFamily: 'HankenGrotesk', fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: azul,
        minimumSize: const Size.fromHeight(50),
        shape: forma,
        side: BorderSide(color: azul, width: 1.5),
        textStyle: const TextStyle(fontFamily: 'HankenGrotesk', fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: Colores.navy, shape: forma),
    chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99))),
  );
}

/// Aplica el color de una sección a todo lo que va dentro.
class ConSeccion extends StatelessWidget {
  const ConSeccion(this.color, this.child, {super.key});
  final Color color;
  final Widget child;
  @override
  Widget build(BuildContext context) => Theme(data: temaIpuc(acento: color, brillo: Theme.of(context).brightness), child: child);
}
```

En `main.dart`: `theme: temaIpuc(), darkTheme: temaIpuc(brillo: Brightness.dark),`.

- [ ] **Step 5: `movil/lib/pantallas/registrar.dart`**

```dart
import 'package:flutter/material.dart';

import '../ui/tema.dart';
import 'formulario_culto.dart';
import 'formulario_hogar.dart';
import 'formulario_persona.dart';
import 'formulario_reporte.dart';
import 'sesion.dart';

typedef OpcionRegistro = ({IconData icono, String titulo, String detalle, Widget Function(Sesion) pantalla});

/// Lo que se puede registrar, para el inicio y para el botón Registrar.
final opcionesRegistro = <OpcionRegistro>[
  (icono: Icons.home_outlined, titulo: 'Culto en casa', detalle: 'Asistencia y ofrenda', pantalla: (s) => FormularioCulto(sesion: s)),
  (icono: Icons.family_restroom, titulo: 'Hogar BIS', detalle: 'La familia completa', pantalla: (s) => FormularioHogar(sesion: s)),
  (icono: Icons.volunteer_activism_outlined, titulo: 'Amigo', detalle: 'Oración y seguimiento', pantalla: (s) => FormularioPersona(sesion: s)),
  (icono: Icons.campaign_outlined, titulo: 'Jornada', detalle: 'Evangelismo por manzanas', pantalla: (s) => FormularioReporte(sesion: s)),
];

/// Pregunta qué se va a registrar y abre su formulario. Termina cuando se cierra el formulario.
Future<void> abrirRegistrar(BuildContext context, Sesion sesion) async {
  final elegida = await showModalBottomSheet<OpcionRegistro>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Text('¿Qué va a registrar?', style: TextStyle(fontFamily: letraTitulo, fontSize: 20, fontWeight: FontWeight.w600)),
        ),
        for (final o in opcionesRegistro)
          ListTile(
            minTileHeight: 64,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Icon(o.icono, color: Theme.of(c).colorScheme.primary),
            title: Text(o.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(o.detalle),
            onTap: () => Navigator.of(c).pop(o),
          ),
      ]),
    ),
  );
  if (elegida == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => elegida.pantalla(sesion)));
}
```

- [ ] **Step 6: `movil/lib/pantallas/principal.dart` completo**

```dart
import 'package:flutter/material.dart';

import '../ui/tema.dart';
import 'inicio.dart';
import 'mapa_zona.dart';
import 'ninos.dart';
import 'registrar.dart';
import 'registros.dart';
import 'sesion.dart';

/// Pantalla principal: Inicio, Mapa, Registros y BIS niños, con el botón Registrar en el centro.
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  int _actual = 0;
  // Al volver de registrar, el inicio se crea de nuevo para actualizar sus números. Registros se actualiza solo.
  int _vuelta = 0;
  // Mapa, Registros y niños se crean al visitarlos la primera vez, para no cargar todo al entrar.
  final _visitadas = <int>{0};

  Future<void> _registrar() async {
    await abrirRegistrar(context, widget.sesion);
    if (mounted) setState(() => _vuelta++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _actual, children: [
          PantallaInicio(key: ValueKey(_vuelta), sesion: widget.sesion),
          _visitadas.contains(1) ? PantallaMapa(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(2) ? PantallaRegistros(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(3) ? PantallaNinos(sesion: widget.sesion) : const SizedBox(),
        ]),
        bottomNavigationBar: BarraPrincipal(
          actual: _actual,
          alElegir: (i) => setState(() { _actual = i; _visitadas.add(i); }),
          alRegistrar: _registrar,
        ),
      );
}

/// Barra inferior. Registrar va en el tercer lugar y no es una pestaña: abre las opciones.
class BarraPrincipal extends StatelessWidget {
  const BarraPrincipal({super.key, required this.actual, required this.alElegir, required this.alRegistrar});
  final int actual;
  final ValueChanged<int> alElegir;
  final VoidCallback alRegistrar;

  static const _registrar = 2;

  @override
  Widget build(BuildContext context) => NavigationBar(
        selectedIndex: actual < _registrar ? actual : actual + 1,
        onDestinationSelected: (i) => i == _registrar ? alRegistrar() : alElegir(i < _registrar ? i : i - 1),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mapa'),
          NavigationDestination(
            icon: CircleAvatar(radius: 20, backgroundColor: Colores.oro, child: Icon(Icons.add, color: Colores.oroTexto, size: 26)),
            label: 'Registrar',
          ),
          NavigationDestination(icon: Icon(Icons.table_rows_outlined), selectedIcon: Icon(Icons.table_rows), label: 'Registros'),
          NavigationDestination(icon: Icon(Icons.child_care_outlined), selectedIcon: Icon(Icons.child_care), label: 'BIS niños'),
        ],
      );
}
```

- [ ] **Step 7: `movil/lib/pantallas/inicio.dart`**

1. Importar `registrar.dart`; quitar las cuatro importaciones de formularios.
2. El encabezado (`Container` con degradado y el `Positioned` con el círculo dorado) pasa a `decoration: const BoxDecoration(color: Colores.navy)` y sin círculo: el `Stack` interior se reemplaza por su `Column`.
3. La etiqueta del rol deja el dorado: `color: Colores.navy2`, texto `'${etiquetaRol[p.rol]}, $alcance'` con `color: Colors.white`.
4. `'¡Hola, $nombre!'` lleva `fontFamily: letraTitulo, fontWeight: FontWeight.w600`.
5. Los dos `Row` de mosaicos pasan a:

```dart
              for (var i = 0; i < opcionesRegistro.length; i += 2) ...[
                Row(children: [
                  for (final (n, o) in opcionesRegistro.sublist(i, i + 2).indexed) ...[
                    if (n > 0) const SizedBox(width: 12),
                    _Mosaico(o.icono, o.titulo, o.detalle, () => _ir(o.pantalla(s))),
                  ],
                ]),
                const SizedBox(height: 12),
              ],
```

6. `_Mosaico` completo:

```dart
class _Mosaico extends StatelessWidget {
  const _Mosaico(this.icono, this.titulo, this.detalle, this.alTocar);
  final IconData icono;
  final String titulo;
  final String detalle;
  final VoidCallback alTocar;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: alTocar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 112),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icono, color: Theme.of(context).colorScheme.primary, size: 28),
                  const SizedBox(height: 14),
                  Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(detalle, style: const TextStyle(color: Colores.tenue, fontSize: 12.5)),
                ]),
              ),
            ),
          ),
        ),
      );
}
```

7. En `_Ancho`, `decoration: const BoxDecoration(color: Colores.navy)`, el recuadro del ícono con `Colores.navy2` y el ícono blanco.

- [ ] **Step 8: Quitar el color de sección de las pantallas y el dorado del GPS**

En `registros.dart`, `detalle.dart` y `ninos.dart`, quitar el `ConSeccion(color, …)` y devolver directamente su `Scaffold`. En `registros.dart` los chips quedan con `selectedColor: Theme.of(context).colorScheme.secondaryContainer`, se conserva el punto de color (`avatar`) y la variable `color` se sigue pasando a `TablaRegistros` hasta la Task 13.

En `campos.dart`, `BotonUbicacion` usa `OutlinedButton.icon` en vez de `FilledButton.icon`, y `avisar` usa `backgroundColor: error ? Colors.red.shade700 : null`.

- [ ] **Step 9: Comprobar y guardar**

Run: `flutter test; flutter analyze`
Expected: todo en verde con 2 pruebas más; sin avisos nuevos.

```bash
git add movil
git commit -m "feat(app): tema azul noche y dorado, letras propias y botón Registrar" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 4: Ingreso de la app

**Files:**
- Create: `movil/lib/ui/plano.dart`, `movil/test/plano_test.dart`
- Modify: `movil/lib/pantallas/ingreso.dart` (método `build`), `movil/lib/pantallas/inicio.dart` (encabezado)
- Test: `movil/test/ingreso_test.dart` (existente, debe seguir pasando)

**Interfaces:**
- Consumes: `Colores`, `letraTitulo`.
- Produces: `casasDelPlano()`, `class Plano extends CustomPainter` con constructor `const Plano()`.

- [ ] **Step 1: Prueba que falla, `movil/test/plano_test.dart`**

```dart
import 'package:evangelismo_ipuc/ui/plano.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dibuja el mismo barrio que la web', () {
    final p = casasDelPlano();
    expect([p.manzanas.length, p.apagadas.length, p.encendidas.length], [88, 755, 125]);
  });
}
```

- [ ] **Step 2: Ver que falla**

Run: `flutter test test/plano_test.dart`
Expected: FAIL, no existe `ui/plano.dart`.

- [ ] **Step 3: `movil/lib/ui/plano.dart`**

```dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tema.dart';

/// Plano de un barrio de noche con algunas casas encendidas. Es un dibujo: no usa casas ni datos reales.
/// Es el mismo de la web (src/lib/plano.ts).
({List<Rect> manzanas, List<Rect> apagadas, List<Rect> encendidas}) casasDelPlano() {
  var k = 7;
  double azar() => (k = (k * 16807) % 2147483647) / 2147483647;
  final manzanas = <Rect>[], apagadas = <Rect>[], encendidas = <Rect>[];
  for (var y = -120.0; y < 700; y += 78) {
    for (var x = -120.0; x < 740; x += 122) {
      manzanas.add(Rect.fromLTWH(x, y, 106, 62));
      for (var i = 0; i < 5; i++) {
        for (var j = 0; j < 2; j++) {
          (azar() < 0.13 ? encendidas : apagadas).add(Rect.fromLTWH(x + 6 + i * 19.5, y + 7 + j * 26, 15, 21));
        }
      }
    }
  }
  return (manzanas: manzanas, apagadas: apagadas, encendidas: encendidas);
}

final _plano = casasDelPlano();

class Plano extends CustomPainter {
  const Plano();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(Colores.navy, BlendMode.src);
    final escala = math.max(size.width / 600, size.height / 560);
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(escala)
      ..rotate(-14 * math.pi / 180)
      ..translate(-300, -280);
    void dibujar(List<Rect> cajas, Color color) {
      final ruta = Path();
      for (final c in cajas) {
        ruta.addRRect(RRect.fromRectAndRadius(c, const Radius.circular(2)));
      }
      canvas.drawPath(ruta, Paint()..color = color);
    }

    dibujar(_plano.manzanas, Colores.navy2.withValues(alpha: 0.5));
    dibujar(_plano.apagadas, const Color(0xFF233A80));
    dibujar(_plano.encendidas, Colores.oro);
  }

  @override
  bool shouldRepaint(Plano anterior) => false;
}
```

- [ ] **Step 4: `build` de `ingreso.dart`**

Conservar la lógica; reemplazar `build` y agregar `import 'dart:math' as math;`, `import 'package:flutter/services.dart';` e `import '../ui/plano.dart';`:

```dart
  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final alto = math.min(215.0, MediaQuery.sizeOf(context).height * 0.28);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: esquema.surface,
        body: SingleChildScrollView(
          child: Column(children: [
            SizedBox(height: alto, width: double.infinity, child: const CustomPaint(painter: Plano())),
            Transform.translate(
              offset: const Offset(0, -22),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                decoration: BoxDecoration(color: esquema.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset('assets/logo-ipuc.png', height: 70, semanticLabel: 'Logo de la Iglesia Pentecostal Unida de Colombia'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text('Evangelismo IPUC Barrio Dangond', style: TextStyle(fontFamily: letraTitulo, fontSize: 23, height: 1.15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 18),
                      TextField(
                        key: const Key('usuario'),
                        controller: _usuario,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Usuario'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('clave'),
                        controller: _clave,
                        obscureText: !_ver,
                        onSubmitted: (_) => _entrar(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          suffixIcon: TextButton(onPressed: () => setState(() => _ver = !_ver), child: Text(_ver ? 'Ocultar' : 'Mostrar')),
                        ),
                      ),
                      if (_error != null)
                        Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: esquema.error, fontWeight: FontWeight.w600))),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: _enviando ? null : _entrar, child: Text(_enviando ? 'Entrando...' : 'Iniciar sesión')),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
```

- [ ] **Step 5: Plano en el encabezado del inicio**

En `inicio.dart`, agregar el fondo como primer hijo del `Stack` exterior del encabezado (importar `../ui/plano.dart`) y quitarle el `decoration` al `Container` que le sigue. La tarjeta de cifras sigue saliendo 44 puntos hacia abajo, porque el `Stack` no recorta:

```dart
            const Positioned.fill(
              child: ColoredBox(color: Colores.navy, child: Opacity(opacity: 0.55, child: CustomPaint(painter: Plano()))),
            ),
```

- [ ] **Step 6: Comprobar y guardar**

Run: `flutter test; flutter analyze`
Expected: las 4 pruebas de ingreso y la del plano en verde.

```bash
git add movil
git commit -m "feat(app): ingreso con el plano del barrio" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

## Parte 2: formularios en una sola pantalla

### Task 5: Reglas de fecha y casas recientes en la web

**Files:**
- Create: `src/lib/fecha.ts`, `src/lib/fecha.test.ts`, `src/lib/culto/recientes.ts`, `src/lib/culto/recientes.test.ts`
- Modify: `src/lib/texto.ts`, `src/lib/culto/validar.ts:9,27`, `src/lib/reporte/validar.ts:32`, `src/components/hogares/DetalleHogar.tsx:52,84,89`, `src/components/personas/DetallePersona.tsx:38,69,74`, `src/app/(app)/bis/ninos/[id]/page.tsx:32,77,81`

**Interfaces:**
- Produces: `hoyColombia(ahora?: Date): string` (`AAAA-MM-DD`); `textoFecha(iso: string, hoy?: string): string`; `sinTildes(t: string): string`; `type CasaReciente = { direccion: string; dueno_casa: string; lat: number; lon: number }`; `casasRecientes(filas: FilaCulto[], tope?: number): CasaReciente[]`.

- [ ] **Step 1: Pruebas que fallan**

`src/lib/fecha.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { hoyColombia, textoFecha } from "./fecha";

describe("fechas", () => {
  it("de noche en Colombia sigue siendo el mismo día aunque en UTC ya sea mañana", () => {
    expect(hoyColombia(new Date("2026-12-23T01:30:00Z"))).toBe("2026-12-22");
    expect(hoyColombia(new Date("2026-12-23T05:00:00Z"))).toBe("2026-12-23");
  });
  it("escribe la fecha en palabras y dice si es hoy", () => {
    expect(textoFecha("2026-12-22", "2026-12-22")).toBe("Hoy, martes 22 de diciembre");
    expect(textoFecha("2026-12-16", "2026-12-22")).toBe("Miércoles 16 de diciembre");
    expect(textoFecha("2025-12-31", "2026-12-22")).toBe("Miércoles 31 de diciembre de 2025");
    expect(textoFecha("", "2026-12-22")).toBe("Sin fecha");
  });
});
```

`src/lib/culto/recientes.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { casasRecientes } from "./recientes";

const f = (direccion: string, dueno_casa: string | null = null, lat = 10) => ({ direccion, dueno_casa, lat, lon: -73 });

describe("casasRecientes", () => {
  it("deja la visita más reciente de cada casa, sin fijarse en mayúsculas, tildes ni espacios", () => {
    const r = casasRecientes([f("Calle 18B # 19-30", "Rosa Pérez", 1), f("Carrera 21 # 17-08"), f("calle 18b  # 19-30", "Otra", 2)]);
    expect(r).toEqual([
      { direccion: "Calle 18B # 19-30", dueno_casa: "Rosa Pérez", lat: 1, lon: -73 },
      { direccion: "Carrera 21 # 17-08", dueno_casa: "", lat: 10, lon: -73 },
    ]);
  });
  it("respeta el tope", () => {
    expect(casasRecientes(Array.from({ length: 20 }, (_, n) => f(`Calle ${n}`)))).toHaveLength(8);
  });
});
```

- [ ] **Step 2: Ver que fallan**

Run: `npx vitest run src/lib/fecha.test.ts src/lib/culto/recientes.test.ts`
Expected: FAIL, no existen los módulos.

- [ ] **Step 3: Código**

`src/lib/fecha.ts`:

```ts
/** La fecha de hoy en Colombia (UTC-5 todo el año). En UTC, después de las 7 p. m. ya sería mañana. */
export const hoyColombia = (ahora = new Date()) => new Date(ahora.getTime() - 5 * 3_600_000).toISOString().slice(0, 10);

const DIAS = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"];
const MESES = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];

/** «Hoy, martes 22 de diciembre» o «Miércoles 16 de diciembre». El año solo aparece si no es el actual. */
export function textoFecha(iso: string, hoy = hoyColombia()): string {
  if (!iso) return "Sin fecha";
  const [anio, mes, dia] = iso.split("-").map(Number);
  const texto = `${DIAS[new Date(Date.UTC(anio, mes - 1, dia)).getUTCDay()]} ${dia} de ${MESES[mes - 1]}`;
  if (iso === hoy) return `Hoy, ${texto}`;
  return texto[0].toUpperCase() + texto.slice(1) + (iso.slice(0, 4) === hoy.slice(0, 4) ? "" : ` de ${anio}`);
}
```

Agregar a `src/lib/texto.ts`:

```ts

/** Para comparar y buscar: sin tildes, en minúsculas y con un solo espacio entre palabras. */
export const sinTildes = (t: string) => t.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().replace(/\s+/g, " ").trim();
```

`src/lib/culto/recientes.ts`:

```ts
import { sinTildes } from "@/lib/texto";

export type CasaReciente = { direccion: string; dueno_casa: string; lat: number; lon: number };
type FilaCulto = { direccion: string; dueno_casa: string | null; lat: number; lon: number };

/** Casas distintas donde ya hubo culto. Las filas vienen de la más reciente a la más antigua. */
export function casasRecientes(filas: FilaCulto[], tope = 8): CasaReciente[] {
  const casas = new Map<string, CasaReciente>();
  for (const f of filas) {
    const clave = sinTildes(f.direccion);
    if (!clave || casas.has(clave)) continue;
    casas.set(clave, { direccion: f.direccion, dueno_casa: f.dueno_casa ?? "", lat: f.lat, lon: f.lon });
    if (casas.size === tope) break;
  }
  return [...casas.values()];
}
```

- [ ] **Step 4: Usar «hoy» de Colombia**

En los cinco archivos de **Files**, cambiar cada `new Date().toISOString().slice(0, 10)` por `hoyColombia()` e importar `import { hoyColombia } from "@/lib/fecha";`. No tocar `casos/page.tsx` (`atendido_en` es un instante), `importar/leer.ts` ni `mapa/capas.ts`.

- [ ] **Step 5: Comprobar y guardar**

Run: comprobación web; `grep -rn "new Date().toISOString().slice" src`
Expected: 88 pruebas en verde; `grep` sin resultados.

```bash
git add -A src
git commit -m "feat(web): casas recientes y «hoy» en hora de Colombia" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 6: Piezas de formulario y culto en la web

**Files:**
- Create: `src/components/ui/Formulario.tsx`, `src/components/ui/UbicacionCasa.tsx`, `src/components/CasasRecientes.tsx`, `src/lib/territorio.ts`
- Modify: `src/components/ui/Controles.tsx`, `src/components/ui/CampoDireccion.tsx:44`, `src/components/FormularioCulto.tsx` (completo), `src/app/globals.css`, `src/app/(app)/cultos/nuevo/page.tsx`

**Interfaces:**
- Consumes: `hoyColombia`, `textoFecha`, `casasRecientes`, `CasaReciente`.
- Produces:
  - `useTerritorio(): { zonas: Zona[]; sectores: Sector[]; fallo: boolean }`
  - `usePrimerError(): { formulario: RefObject<HTMLFormElement | null>; irAlError: () => void }`
  - `esOtro(e: FormEvent): boolean`
  - `<Plegable titulo resumen? abierto? error? children />`
  - `<LineaContexto texto abierta? children />`
  - `<SelectorZona zonas valor nombre? puedeElegir error? alCambiar />`
  - `<BarraGuardar resumen texto enviando aviso? otro? />`
  - `<Falta>{mensaje}</Falta>`: mensaje de campo con error, marcado con `data-falta`
  - `<ContadorFila nombre etiqueta valor alCambiar error? />`
  - `<UbicacionCasa zonas sectores marcador precision? error? aviso? alUbicar(lat, lon, precision) />`

- [ ] **Step 1: `src/lib/territorio.ts`**

```ts
"use client";
import { useEffect, useState } from "react";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import type { Sector, Zona } from "@/lib/tipos";

/** Zonas y sectores para los formularios. Se cargan una vez. */
export function useTerritorio() {
  const [t, setT] = useState<{ zonas: Zona[]; sectores: Sector[]; fallo: boolean }>({ zonas: [], sectores: [], fallo: false });
  useEffect(() => {
    const db = crearClienteNavegador();
    void Promise.all([db.from("zonas").select("*").order("numero"), db.from("sectores").select("*").order("numero")]).then(([z, s]) =>
      setT({ zonas: (z.data ?? []) as Zona[], sectores: (s.data ?? []) as Sector[], fallo: !!(z.error || s.error) }));
  }, []);
  return t;
}
export const FALLO_ZONAS = "No se pudieron cargar las zonas. Revise su conexión y recargue la página.";
export const FALLO_GUARDAR = "No se pudo guardar. Revise su conexión e intente de nuevo; lo escrito no se ha perdido.";
```

- [ ] **Step 2: `src/components/ui/Formulario.tsx`**

```tsx
"use client";
import { useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { AlertCircle, ChevronDown, Layers } from "lucide-react";
import { Campo } from "@/components/ui/Controles";
import type { Zona } from "@/lib/tipos";

/** Al fallar la revisión, abre lo plegado que tenga el primer error, baja hasta él y pone el cursor en su campo. */
export function usePrimerError() {
  const formulario = useRef<HTMLFormElement>(null);
  const [intento, setIntento] = useState(0);
  useEffect(() => {
    const falta = intento ? formulario.current?.querySelector<HTMLElement>("[data-falta]") : null;
    if (!falta) return;
    for (let d = falta.closest("details"); d; d = d.parentElement?.closest("details") ?? null) d.open = true;
    falta.scrollIntoView({ block: "center" });
    falta.closest(".campo")?.querySelector<HTMLElement>("input, select, textarea")?.focus({ preventScroll: true });
  }, [intento]);
  return { formulario, irAlError: () => setIntento((n) => n + 1) };
}

/** Si se envió con «Guardar y registrar otro». */
export const esOtro = (e: FormEvent) => (e.nativeEvent as SubmitEvent).submitter?.getAttribute("value") === "otro";

/**
 * Parte opcional de un formulario. [abierto] solo cuenta al aparecer: después la abre y la cierra la persona.
 * El contenido se crea al abrirla la primera vez (un mapa dentro no se carga si no se usa) o si tiene un error.
 */
export function Plegable({ titulo, resumen = "Opcional", abierto = false, error = false, children }: {
  titulo: string; resumen?: string; abierto?: boolean; error?: boolean; children: ReactNode;
}) {
  const [alAparecer] = useState(abierto);
  const [visto, setVisto] = useState(abierto);
  return (
    <details className="plegable" open={alAparecer} onToggle={(e) => { if (e.currentTarget.open) setVisto(true); }}>
      <summary><b>{titulo}</b><span>{resumen}</span><ChevronDown size={18} aria-hidden="true" /></summary>
      {(visto || error) && <div className="plegable-contenido">{children}</div>}
    </details>
  );
}

/** «Hoy, martes 22 de diciembre, Zona 3» con Cambiar. */
export function LineaContexto({ texto, abierta = false, children }: { texto: string; abierta?: boolean; children: ReactNode }) {
  const [alAparecer] = useState(abierta);
  return (
    <details className="contexto" open={alAparecer}>
      <summary><b>{texto}</b><span>Cambiar</span></summary>
      <div className="rejilla-campos">{children}</div>
    </details>
  );
}

export function SelectorZona({ zonas, valor, nombre, puedeElegir, error, alCambiar }: {
  zonas: Zona[]; valor: string; nombre?: string; puedeElegir: boolean; error?: string; alCambiar: (id: string) => void;
}) {
  if (!puedeElegir) return <div className="campo"><span><Layers size={16} /> Zona</span><b>{nombre ?? "..."}</b></div>;
  return (
    <Campo etiqueta="Zona" error={error} icono={<Layers size={16} />}>
      <select name="zona_id" value={valor} onChange={(e) => alCambiar(e.target.value)}>
        <option value="">Seleccione una zona...</option>
        {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
      </select>
    </Campo>
  );
}

/** Barra fija con el resumen y los botones. El principal va primero para que Enter lo use. */
export function BarraGuardar({ resumen, texto, enviando, aviso, otro = false }: {
  resumen: ReactNode; texto: string; enviando: boolean; aviso?: string; otro?: boolean;
}) {
  return (
    <div className="barra-guardar">
      {aviso && <p className="aviso aviso-peligro" role="alert"><AlertCircle size={18} /><span>{aviso}</span></p>}
      <p className="barra-resumen">{resumen}</p>
      <div className="barra-botones">
        <button className="boton grande" disabled={enviando}>{enviando ? "Guardando..." : texto}</button>
        {otro && <button className="boton secundario grande" name="modo" value="otro" disabled={enviando}>Guardar y registrar otro</button>}
      </div>
    </div>
  );
}
```

- [ ] **Step 3: `Controles.tsx`**

Agregar `Falta` y `ContadorFila`, y usar `Falta` en `Campo`. `Paso` se queda hasta la Task 8.

```tsx
/** Mensaje de un campo con error. usePrimerError lo busca por data-falta. */
export function Falta({ children }: { children?: ReactNode }) {
  return children ? <span className="error" role="alert" data-falta>{children}</span> : null;
}

/** Contador en una línea: etiqueta a la izquierda, − número + a la derecha. */
export function ContadorFila({ nombre, etiqueta, valor, alCambiar, error }: {
  nombre: string; etiqueta: string; valor: string; alCambiar: (v: string) => void; error?: string;
}) {
  return (
    <div className="campo contador-fila">
      <span>{etiqueta}</span>
      <Contador nombre={nombre} etiqueta={etiqueta} valor={valor} alCambiar={alCambiar} />
      <Falta>{error}</Falta>
    </div>
  );
}
```

En `Campo`, la línea del error pasa a `<Falta>{error}</Falta>`. En `CampoDireccion.tsx:44`, igual (`{error && …}` → `<Falta>{error}</Falta>`, importado de `./Controles`).

- [ ] **Step 4: `src/components/ui/UbicacionCasa.tsx`**

```tsx
"use client";
import { AlertCircle, CheckCircle2, Crosshair, Home } from "lucide-react";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import { Falta } from "@/components/ui/Controles";
import { useGps } from "@/lib/gps";
import { TEXTO_FUENTE, useCasa } from "@/lib/mapa/casa";
import type { Sector, Zona } from "@/lib/tipos";

/** Mapa para marcar la casa, con GPS y la casa que detecta la base de datos. */
export default function UbicacionCasa({ zonas, sectores, marcador, precision, error, aviso, alUbicar }: {
  zonas: Zona[]; sectores: Sector[]; marcador: { lat: number; lon: number } | null; precision?: number | null;
  error?: string; aviso?: string; alUbicar: (lat: number, lon: number, precision: number | null) => void;
}) {
  const gps = useGps();
  const casa = useCasa(marcador);
  return (
    <div className="campo">
      <div className="ubicacion">
        <MapaPuntosDinamico zonas={zonas} sectores={sectores} marcador={marcador} casa={casa?.geometria} alElegir={(lat, lon) => alUbicar(lat, lon, null)} />
        <button type="button" className="boton secundario" onClick={() => gps.pedir((p) => alUbicar(p.lat, p.lon, p.precision))} disabled={gps.buscando}>
          <Crosshair size={18} /><span>{gps.buscando ? "Buscando ubicación..." : "Usar mi ubicación"}</span>
        </button>
      </div>
      <p className="tenue ubicacion-estado" aria-live="polite">
        {!marcador ? "Toque el mapa para marcar la casa."
          : casa ? <><Home size={15} /> {TEXTO_FUENTE[casa.fuente]}{precision ? ` (precisión ${precision} m)` : ""}</>
          : <><CheckCircle2 size={15} /> Casa marcada</>}
      </p>
      {aviso && <p className="aviso" role="status"><AlertCircle size={18} /><span>{aviso}</span></p>}
      {gps.error && <span className="error" role="alert">{gps.error}</span>}
      <Falta>{error}</Falta>
    </div>
  );
}
```

- [ ] **Step 5: `src/components/CasasRecientes.tsx`**

```tsx
"use client";
import { useEffect, useState } from "react";
import { casasRecientes, type CasaReciente } from "@/lib/culto/recientes";
import { crearClienteNavegador } from "@/lib/supabase/cliente";

/** Casas donde ya hubo culto en la zona: tocar una llena dirección, dueño y punto. [vuelta] la recarga. */
export default function CasasRecientes({ zonaId, vuelta, elegida, alElegir }: {
  zonaId: string; vuelta: number; elegida: string; alElegir: (c: CasaReciente) => void;
}) {
  const [r, setR] = useState<{ zona: string; casas: CasaReciente[] }>({ zona: "", casas: [] });
  useEffect(() => {
    if (!zonaId) return;
    let vigente = true;
    void crearClienteNavegador().from("cultos").select("direccion,dueno_casa,lat,lon").eq("zona_id", zonaId)
      .order("fecha", { ascending: false }).limit(200)
      .then(({ data }) => { if (vigente) setR({ zona: zonaId, casas: casasRecientes(data ?? []) }); });
    return () => { vigente = false; };
  }, [zonaId, vuelta]);
  // Sin conexión o sin cultos anteriores no se muestra nada: la dirección se escribe igual.
  if (r.zona !== zonaId || r.casas.length === 0) return null;
  return (
    <div className="recientes" role="group" aria-label="Casas recientes">
      <p>Casas recientes</p>
      <div>
        {r.casas.map((c) => (
          <button key={c.direccion} type="button" aria-pressed={elegida === c.direccion} onClick={() => alElegir(c)}>
            <b>{c.direccion}</b>{c.dueno_casa && <small>{c.dueno_casa}</small>}
          </button>
        ))}
      </div>
    </div>
  );
}
```

- [ ] **Step 6: `src/components/FormularioCulto.tsx` completo**

```tsx
"use client";
import { useMemo, useState, type FormEvent } from "react";
import { CheckCircle2 } from "lucide-react";
import CasasRecientes from "@/components/CasasRecientes";
import { usePerfil } from "@/components/ContextoPerfil";
import CampoDireccion from "@/components/ui/CampoDireccion";
import { Campo, ContadorFila, SiNo } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, LineaContexto, Plegable, SelectorZona, usePrimerError } from "@/components/ui/Formulario";
import UbicacionCasa from "@/components/ui/UbicacionCasa";
import type { CasaReciente } from "@/lib/culto/recientes";
import { aFilaCulto, cultoVacio, validarCulto, type DatosCulto, type ErroresCulto } from "@/lib/culto/validar";
import { textoFecha } from "@/lib/fecha";
import { zonaDePunto } from "@/lib/mapa/zonaDePunto";
import { eligeZona, zonasPermitidas } from "@/lib/roles";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { FALLO_GUARDAR, FALLO_ZONAS, useTerritorio } from "@/lib/territorio";

type Props = { inicial?: DatosCulto; cultoId?: string; conNombre?: { hermanos: number; amigos: number }; alGuardar: (id: string) => void };
const entero = (t: string) => (/^\d+$/.test(t) ? +t : 0);

export default function FormularioCulto({ inicial, cultoId, conNombre, alGuardar }: Props) {
  const perfil = usePerfil();
  const puedeElegir = eligeZona(perfil);
  const { zonas, sectores, fallo } = useTerritorio();
  const { formulario, irAlError } = usePrimerError();
  const [d, setD] = useState<DatosCulto>(() => inicial ?? cultoVacio(perfil.zona_id ?? ""));
  const [errores, setErrores] = useState<ErroresCulto>({});
  const [aviso, setAviso] = useState("");
  const [avisoPunto, setAvisoPunto] = useState("");
  const [enviando, setEnviando] = useState(false);
  // Cultos guardados con «registrar otro»: al cambiar, el formulario se crea de nuevo.
  const [vuelta, setVuelta] = useState(0);

  const permitidas = useMemo(() => zonasPermitidas(perfil, zonas), [perfil, zonas]);
  const marcador = useMemo(() => (d.lat !== null && d.lon !== null ? { lat: d.lat, lon: d.lon } : null), [d.lat, d.lon]);
  const nombreZona = zonas.find((z) => z.id === d.zona_id)?.nombre;
  // Al corregir un campo se quita su mensaje de error, sin esperar al siguiente intento de guardar.
  const quitarError = (c: keyof ErroresCulto) => setErrores((e) => (e[c] ? { ...e, [c]: undefined } : e));
  const poner = <K extends keyof DatosCulto>(c: K, v: DatosCulto[K]) => { setD((a) => ({ ...a, [c]: v })); quitarError(c); };

  // Ubica la casa y, si la persona maneja varias zonas, propone la zona donde cayó el punto.
  function ubicar(lat: number, lon: number, precision: number | null) {
    const zona = zonaDePunto(permitidas, lat, lon);
    const zonaFinal = puedeElegir && zona ? zona.id : d.zona_id;
    setD((a) => ({ ...a, lat, lon, precision_m: precision, zona_id: zonaFinal }));
    quitarError("ubicacion");
    if (zonaFinal) quitarError("zona_id");
    const nombre = permitidas.find((z) => z.id === zonaFinal)?.nombre ?? "sus zonas";
    setAvisoPunto(zona?.id === zonaFinal ? "" : `La ubicación queda fuera de ${nombre}. Verifique el punto en el mapa antes de guardar.`);
  }

  function elegirCasa(c: CasaReciente) {
    setD((a) => ({ ...a, direccion: c.direccion, dueno_casa: c.dueno_casa, lat: c.lat, lon: c.lon, precision_m: null }));
    setErrores((e) => ({ ...e, direccion: undefined, ubicacion: undefined }));
    setAvisoPunto("");
  }

  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarCulto(d);
    setErrores(encontrados);
    setAviso("");
    if (Object.keys(encontrados).length) { irAlError(); return; }
    setEnviando(true);
    // Al corregir no se manda la lista (null): los nombres se quedan como están y la base suma los totales.
    const r = await crearClienteNavegador().rpc("guardar_culto", { p_culto: aFilaCulto(d, cultoId), p_asistentes: cultoId ? null : [] });
    setEnviando(false);
    if (r.error || !r.data) {
      setAviso(r.error?.code === "42501" ? "No tiene permiso para corregir este registro." : FALLO_GUARDAR);
      return;
    }
    if (!otro) { alGuardar(r.data as string); return; }
    setD({ ...cultoVacio(d.zona_id), fecha: d.fecha });
    setAvisoPunto("");
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }

  const hermanos = entero(d.hermanos_sin_nombre) + (conNombre?.hermanos ?? 0);
  const amigos = entero(d.amigos_sin_nombre) + (conNombre?.amigos ?? 0);
  const total = hermanos + amigos + entero(d.ninos);

  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate>
      {vuelta > 0 && <p className="exito-box" role="status"><CheckCircle2 size={18} /><span>Culto guardado. Ya puede registrar el siguiente.</span></p>}

      <LineaContexto texto={`${textoFecha(d.fecha)}, ${nombreZona ?? "elija la zona"}`} abierta={!d.zona_id}>
        <Campo etiqueta="Fecha del culto" error={errores.fecha}>
          <input name="fecha" type="date" value={d.fecha} onChange={(e) => poner("fecha", e.target.value)} />
        </Campo>
        <SelectorZona zonas={permitidas} valor={d.zona_id} nombre={nombreZona} puedeElegir={puedeElegir} error={errores.zona_id} alCambiar={(z) => poner("zona_id", z)} />
      </LineaContexto>

      <section className="tarjeta pila">
        <h2>La casa</h2>
        {!cultoId && <CasasRecientes zonaId={d.zona_id} vuelta={vuelta} elegida={d.direccion} alElegir={elegirCasa} />}
        <CampoDireccion etiqueta="Dirección de la casa" ayuda="Ej: Calle 18B # 19-30" valor={d.direccion} error={errores.direccion}
          alCambiar={(v) => poner("direccion", v)} alUbicar={(lat, lon) => ubicar(lat, lon, null)} />
        <UbicacionCasa zonas={zonas} sectores={sectores} marcador={marcador} precision={d.precision_m} error={errores.ubicacion} aviso={avisoPunto} alUbicar={ubicar} />
      </section>

      <section className="tarjeta pila">
        <h2>Asistencia y ofrenda</h2>
        {conNombre && conNombre.hermanos + conNombre.amigos > 0 && (
          <p className="tenue">En la lista hay {conNombre.hermanos} hermanos y {conNombre.amigos} amigos con nombre. Los nombres se corrigen desde la app.</p>
        )}
        <div>
          <ContadorFila nombre="hermanos_sin_nombre" etiqueta={conNombre?.hermanos ? "Hermanos sin nombre" : "Hermanos"} valor={d.hermanos_sin_nombre}
            alCambiar={(v) => poner("hermanos_sin_nombre", v)} error={errores.hermanos_sin_nombre} />
          <ContadorFila nombre="amigos_sin_nombre" etiqueta={conNombre?.amigos ? "Amigos sin nombre" : "Amigos"} valor={d.amigos_sin_nombre}
            alCambiar={(v) => poner("amigos_sin_nombre", v)} error={errores.amigos_sin_nombre} />
          <ContadorFila nombre="ninos" etiqueta="Niños" valor={d.ninos} alCambiar={(v) => poner("ninos", v)} error={errores.ninos} />
        </div>
        <Campo etiqueta="Ofrenda (pesos)" error={errores.ofrenda}>
          <input name="ofrenda" inputMode="numeric" placeholder="Ej: 50.000" value={d.ofrenda} onChange={(e) => poner("ofrenda", e.target.value)} />
        </Campo>
      </section>

      <Plegable titulo="Dueño de la casa" resumen={d.dueno_casa.trim() || "Opcional"} abierto={!!inicial?.dueno_casa}>
        <Campo etiqueta="Nombre del dueño">
          <input name="dueno_casa" placeholder="Ej: Hna. Rosa Pérez" value={d.dueno_casa} onChange={(e) => poner("dueno_casa", e.target.value)} />
        </Campo>
      </Plegable>

      <Plegable titulo="Enfermos y observaciones" resumen={d.hubo_enfermos ? "Hubo enfermos" : d.observaciones.trim() ? "Con observaciones" : "Opcional"}
        abierto={!!inicial && (inicial.hubo_enfermos || !!inicial.observaciones)}>
        <div className="rejilla-campos">
          <div className="campo">
            <span>¿Hubo personas enfermas?</span>
            <SiNo etiqueta="Hubo personas enfermas" valor={d.hubo_enfermos}
              alCambiar={(v) => setD((a) => ({ ...a, hubo_enfermos: v, se_oro_enfermos: v ? a.se_oro_enfermos : false }))} />
          </div>
          {d.hubo_enfermos && (
            <div className="campo">
              <span>¿Se oró por ellas?</span>
              <SiNo etiqueta="Se oró por los enfermos" valor={d.se_oro_enfermos} alCambiar={(v) => poner("se_oro_enfermos", v)} />
            </div>
          )}
        </div>
        <Campo etiqueta="Observaciones">
          <textarea name="observaciones" value={d.observaciones} onChange={(e) => poner("observaciones", e.target.value)} />
        </Campo>
      </Plegable>

      <BarraGuardar resumen={<b>{total} {total === 1 ? "persona" : "personas"}</b>} texto={cultoId ? "Guardar corrección" : "Guardar culto"}
        enviando={enviando} aviso={aviso || (fallo ? FALLO_ZONAS : "")} otro={!cultoId} />
    </form>
  );
}
```

En `cultos/nuevo/page.tsx`, el título queda `<h1>Nuevo culto</h1>` y se quita la importación de `Home`.

- [ ] **Step 7: CSS de formularios en `globals.css`**

Reemplazar el bloque «Contador − / +» y la regla `.ubicacion` con sus dos variantes, y agregar el resto. Las reglas `.formulario-con-resumen` y `.resumen*` se quedan hasta la Task 8.

```css
/* Contador − número + */
.contador { display: inline-flex; align-items: center; gap: 4px; }
.contador button {
  width: 48px; height: 48px; flex-shrink: 0; border: 0; border-radius: 50%; cursor: pointer; font: inherit; font-size: 1.5rem; font-weight: 600; line-height: 1;
  background: var(--suave); color: var(--azul);
}
.contador button:hover:not(:disabled) { background: var(--marca-borde); }
.contador button:disabled { opacity: 0.4; cursor: not-allowed; }
.campo .contador input { width: 76px; min-height: 48px; padding: 0; text-align: center; font-size: 1.35rem; font-weight: 700; font-variant-numeric: tabular-nums; border-color: transparent; background: transparent; }
.contador-fila { display: grid; grid-template-columns: 1fr auto; align-items: center; padding: 8px 0; border-bottom: 1px solid var(--linea); }
.contador-fila:last-child { border-bottom: 0; }
.campo.contador-fila > span:first-child { font-size: 1rem; color: var(--texto); }
.contador-fila .error { grid-column: 1 / -1; }

/* Formulario en una sola pantalla */
.formulario { display: flex; flex-direction: column; gap: 14px; max-width: 760px; }
.ubicacion { display: flex; flex-direction: column; gap: 10px; }
.ubicacion .mapa { height: 260px; min-height: 0; box-shadow: none; }
.ubicacion-estado { display: flex; align-items: center; gap: 6px; }

.contexto, .plegable { background: var(--superficie); border: 1px solid var(--linea); border-radius: 14px; }
.contexto > summary, .plegable > summary { display: flex; align-items: center; gap: 10px; min-height: 54px; padding: 8px 20px; cursor: pointer; list-style: none; }
.contexto > summary::-webkit-details-marker, .plegable > summary::-webkit-details-marker { display: none; }
.contexto > summary > span { margin-left: auto; color: var(--azul); font-weight: 700; }
.contexto > div { padding: 6px 20px 20px; }
.plegable > summary > span { margin-left: auto; color: var(--tenue); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.plegable > summary > svg { color: var(--tenue); flex-shrink: 0; transition: transform 0.15s; }
.plegable[open] > summary > svg { transform: rotate(180deg); }
.plegable-contenido { display: flex; flex-direction: column; gap: 14px; padding: 6px 20px 20px; }

.recientes > p { font-weight: 700; font-size: 0.84rem; color: var(--texto-secundario); margin-bottom: 6px; }
.recientes > div { display: flex; gap: 8px; overflow-x: auto; padding-bottom: 4px; }
.recientes button {
  flex: 0 0 auto; min-height: 48px; padding: 6px 14px; text-align: left; cursor: pointer; font: inherit; line-height: 1.25;
  background: var(--superficie); color: var(--texto); border: 1.5px solid var(--linea-fuerte); border-radius: 12px;
}
.recientes button[aria-pressed="true"] { border-color: var(--azul); background: var(--suave); }
.recientes b, .recientes small { display: block; }
.recientes small { color: var(--tenue); }

.barra-guardar {
  position: sticky; bottom: calc(var(--alto-nav) + 8px); z-index: 9; display: flex; flex-wrap: wrap; align-items: center; gap: 10px 16px;
  padding: 12px 20px; background: var(--superficie); border: 1px solid var(--linea); border-radius: 14px; box-shadow: var(--sombra-lg);
}
.barra-guardar .aviso { flex: 1 0 100%; }
.barra-resumen { flex: 1 1 auto; }
.barra-resumen b { font-family: var(--letra-titulo), sans-serif; font-size: 1.2rem; }
.barra-botones { display: flex; gap: 8px; }
@media (min-width: 960px) { .barra-guardar { bottom: 16px; } }
@media (max-width: 620px) {
  .barra-guardar { padding: 10px 12px; }
  .barra-resumen { flex-basis: 100%; }
  .barra-botones { flex: 1; }
  .barra-botones .boton { flex: 1 1 0; min-width: 0; padding: 4px 10px; font-size: 0.92rem; white-space: normal; line-height: 1.15; }
}
```

- [ ] **Step 8: Comprobar y guardar**

Run: comprobación web y `npm run build`
Expected: 88 pruebas en verde, `tsc` limpio, ESLint sin errores nuevos, build correcto.

```bash
git add -A src
git commit -m "feat(web): culto en una sola pantalla con casas recientes" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 7: Hogar BIS y amigo en la web

**Files:**
- Modify: `src/components/hogares/FormularioHogar.tsx`, `src/components/personas/FormularioPersona.tsx`, `src/app/(app)/bis/nuevo/page.tsx`, `src/app/(app)/amigos/nuevo/page.tsx`

**Interfaces:**
- Consumes: todo lo que produce la Task 6.
- Las props de los dos formularios no cambian.

- [ ] **Step 1: Estado de `FormularioHogar.tsx`**

Importaciones: quitar `Crosshair, Save, AlertCircle, Phone, Layers, Users, Home`, `useGps`, `useCasa`, `TEXTO_FUENTE`, `MapaPuntosDinamico`, `Paso` y los tipos `Sector, Zona`; agregar:

```tsx
import { Baby, CheckCircle2, ShieldCheck, Trash2, UserPlus } from "lucide-react";
import { Campo, Falta, SiNo } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, LineaContexto, Plegable, SelectorZona, usePrimerError } from "@/components/ui/Formulario";
import UbicacionCasa from "@/components/ui/UbicacionCasa";
import { FALLO_GUARDAR, FALLO_ZONAS, useTerritorio } from "@/lib/territorio";
```

Reemplazar los estados `zonas`, `sectores`, `gps`, `casa` y el `useEffect` de carga por:

```tsx
  const { zonas, sectores, fallo } = useTerritorio();
  const { formulario, irAlError } = usePrimerError();
  const [vuelta, setVuelta] = useState(0);
```

`enviar` queda (y `hayErrores` se borra):

```tsx
  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarHogar(d);
    setErrores(encontrados);
    setAviso("");
    if (Object.values(encontrados).some(Boolean)) { irAlError(); return; }
    setEnviando(true);
    const { data, error } = await crearClienteNavegador().rpc("guardar_hogar", aParametrosHogar(d));
    setEnviando(false);
    if (error || !data) { setAviso(FALLO_GUARDAR); return; }
    if (!otro) { alGuardar(data as string); return; }
    setD(hogarVacio(d.zona_id, cultoId));
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }
```

- [ ] **Step 2: `return` de `FormularioHogar.tsx`**

```tsx
  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate>
      {vuelta > 0 && <p className="exito-box" role="status"><CheckCircle2 size={18} /><span>Hogar guardado. Ya puede registrar el siguiente.</span></p>}

      <LineaContexto texto={nombreZona ?? "Elija la zona"} abierta={!d.zona_id}>
        <SelectorZona zonas={permitidas} valor={d.zona_id} nombre={nombreZona} puedeElegir={puedeElegir} error={errores.zona_id} alCambiar={(z) => poner("zona_id", z)} />
      </LineaContexto>

      <section className="tarjeta pila">
        <h2>El hogar</h2>
        <Campo etiqueta="Familia" error={errores.familia}>
          <input name="familia" placeholder="Ej: Familia Pérez Gómez" value={d.familia} onChange={(e) => poner("familia", e.target.value)} />
        </Campo>
        <CampoDireccion etiqueta="Dirección" ayuda="Ej: Calle 17 # 20-15" valor={d.direccion} error={errores.direccion}
          alCambiar={(v) => poner("direccion", v)} alUbicar={(lat, lon) => ubicar(lat, lon)} />
        <UbicacionCasa zonas={zonas} sectores={sectores} marcador={marcador} precision={d.precision_m} alUbicar={ubicar} />
      </section>

      <Plegable titulo="Contacto del hogar" resumen={d.telefono.trim() || d.atendio.trim() || "Opcional"} error={!!errores.telefono}
        abierto={!!inicial && !!(inicial.telefono || inicial.atendio)}>
        <div className="rejilla-campos">
          <Campo etiqueta="Teléfono del hogar" error={errores.telefono}>
            <input name="telefono" type="tel" inputMode="tel" placeholder="Ej: 300 123 4567" value={d.telefono} onChange={(e) => poner("telefono", e.target.value)} />
          </Campo>
          <Campo etiqueta="Quién recibió la visita">
            <input name="atendio" placeholder="Ej: la abuela, señora Carmen" value={d.atendio} onChange={(e) => poner("atendio", e.target.value)} />
          </Campo>
        </div>
      </Plegable>

      <section className="tarjeta pila">
        <h2>Integrantes de la familia</h2>
        <p className="tenue">Todas las personas que viven en el hogar, incluidos los niños.</p>
        {d.integrantes.length === 0 && <Falta>{errores.integrantes}</Falta>}
        {d.integrantes.map((i, n) => (
          <fieldset key={n} className="integrante" aria-label={`Integrante ${n + 1}`}>
            <legend>{i.nombre.trim() || `Integrante ${n + 1}`}{esMenor(i) && <span className="badge badge-marca">Menor</span>}</legend>
            <Campo etiqueta="Nombre completo" error={errorDe(n, "nombre")}>
              <input name={`integrante-${n}-nombre`} value={i.nombre} onChange={(e) => ponerIntegrante(n, "nombre", e.target.value)} />
            </Campo>
            <div className="rejilla-campos rejilla-4">
              <Campo etiqueta="Edad (años)" error={errorDe(n, "edad")}>
                <input name={`integrante-${n}-edad`} inputMode="numeric" value={i.edad} onChange={(e) => ponerIntegrante(n, "edad", e.target.value)} />
              </Campo>
              <Campo etiqueta="Parentesco" error={errorDe(n, "parentesco")}>
                <select name={`integrante-${n}-parentesco`} value={i.parentesco} onChange={(e) => ponerIntegrante(n, "parentesco", e.target.value)}>
                  <option value="">Elija...</option>
                  {PARENTESCOS.map((p) => <option key={p}>{p}</option>)}
                </select>
              </Campo>
            </div>
            <Plegable titulo="Más datos" resumen={esMenor(i) ? "Oración, colegio, salud" : "Teléfono, oración"}
              error={!!(errorDe(n, "telefono") || errorDe(n, "peticion"))}
              abierto={!!i.id && (i.enfermo || i.pide_oracion || i.entrego_vida || !!(i.telefono || i.colegio || i.salud))}>
              <Campo etiqueta="Teléfono" error={errorDe(n, "telefono")}>
                <input name={`integrante-${n}-telefono`} type="tel" inputMode="tel" value={i.telefono} onChange={(e) => ponerIntegrante(n, "telefono", e.target.value)} />
              </Campo>
              <div className="rejilla-campos">
                <div className="campo"><span>¿Está enfermo?</span><SiNo etiqueta={`Integrante ${n + 1} enfermo`} valor={i.enfermo} alCambiar={(v) => ponerIntegrante(n, "enfermo", v)} /></div>
                <div className="campo"><span>¿Pide oración?</span><SiNo etiqueta={`Integrante ${n + 1} pide oración`} valor={i.pide_oracion} alCambiar={(v) => ponerIntegrante(n, "pide_oracion", v)} /></div>
                <div className="campo"><span>¿Se entregó a Cristo?</span><SiNo etiqueta={`Integrante ${n + 1} se entregó`} valor={i.entrego_vida} alCambiar={(v) => ponerIntegrante(n, "entrego_vida", v)} /></div>
                <Campo etiqueta="Seguimiento">
                  <select value={i.estado_seguimiento} onChange={(e) => ponerIntegrante(n, "estado_seguimiento", e.target.value as EstadoSeguimiento)}>
                    {Object.entries(ETIQUETA_ESTADO).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
                  </select>
                </Campo>
              </div>
              {i.pide_oracion && (
                <Campo etiqueta="Petición de oración" error={errorDe(n, "peticion")}>
                  <input name={`integrante-${n}-peticion`} value={i.peticion} onChange={(e) => ponerIntegrante(n, "peticion", e.target.value)} />
                </Campo>
              )}
              {esMenor(i) && (
                <div className="ficha-nino">
                  <p className="ficha-nino-titulo"><Baby size={16} /> Ficha del niño (BIS niños)</p>
                  <div className="rejilla-campos">
                    <Campo etiqueta="Colegio">
                      <input name={`integrante-${n}-colegio`} value={i.colegio} onChange={(e) => ponerIntegrante(n, "colegio", e.target.value)} />
                    </Campo>
                    <Campo etiqueta="Grado">
                      <input name={`integrante-${n}-grado`} placeholder="Ej: 3°" value={i.grado} onChange={(e) => ponerIntegrante(n, "grado", e.target.value)} />
                    </Campo>
                    <Campo etiqueta="Talla de ropa">
                      <input name={`integrante-${n}-talla`} placeholder="Ej: 10" value={i.talla} onChange={(e) => ponerIntegrante(n, "talla", e.target.value)} />
                    </Campo>
                    <div className="campo"><span>¿Va a la escuela dominical?</span>
                      <SiNo etiqueta={`Integrante ${n + 1} escuela dominical`} valor={i.escuela_dominical} alCambiar={(v) => ponerIntegrante(n, "escuela_dominical", v)} /></div>
                  </div>
                  <Campo etiqueta="Salud o necesidades especiales">
                    <input name={`integrante-${n}-salud`} placeholder="Ej: asma, necesita lentes, discapacidad" value={i.salud} onChange={(e) => ponerIntegrante(n, "salud", e.target.value)} />
                  </Campo>
                </div>
              )}
            </Plegable>
            {d.integrantes.length > 1 && (
              <button type="button" className="boton peligro" style={{ alignSelf: "flex-start" }} onClick={() => quitar(n)}><Trash2 size={16} /><span>Quitar integrante</span></button>
            )}
          </fieldset>
        ))}
        <button type="button" className="boton secundario" onClick={agregar}><UserPlus size={18} /><span>Agregar integrante</span></button>
      </section>

      {hayMenores(d) && (
        <section className="tarjeta pila campo">
          <h2><ShieldCheck size={22} /><span>Autorización para los menores</span></h2>
          <label className={`casilla ${d.autorizacion_menores ? "casilla-activa" : ""}`}>
            <input name="autorizacion_menores" type="checkbox" checked={d.autorizacion_menores} onChange={(e) => poner("autorizacion_menores", e.target.checked)} />
            <span>El adulto responsable autorizó que la iglesia guarde los datos de los menores de este hogar para su acompañamiento espiritual y social (Ley 1581 de 2012).</span>
          </label>
          <Falta>{errores.autorizacion_menores}</Falta>
        </section>
      )}

      <Plegable titulo="Necesidad y seguimiento" resumen={d.pide_oracion ? "Pide oración" : d.calamidad.trim() || "Opcional"} error={!!errores.peticion}
        abierto={!!inicial && !!(inicial.calamidad || inicial.pide_oracion || inicial.notas)}>
        <Campo etiqueta="Calamidad o necesidad">
          <textarea name="calamidad" placeholder="Ej: perdieron la casa en la creciente, falta de alimentos" value={d.calamidad} onChange={(e) => poner("calamidad", e.target.value)} />
        </Campo>
        <div className="campo"><span>¿El hogar pide oración?</span><SiNo etiqueta="El hogar pide oración" valor={d.pide_oracion} alCambiar={(v) => poner("pide_oracion", v)} /></div>
        {d.pide_oracion && (
          <Campo etiqueta="Petición del hogar" error={errores.peticion}>
            <textarea name="peticion" value={d.peticion} onChange={(e) => poner("peticion", e.target.value)} />
          </Campo>
        )}
        <Campo etiqueta="Seguimiento del hogar">
          <select name="estado_seguimiento" value={d.estado_seguimiento} onChange={(e) => poner("estado_seguimiento", e.target.value as EstadoSeguimiento)}>
            {Object.entries(ETIQUETA_ESTADO).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
          </select>
        </Campo>
        <Campo etiqueta="Notas">
          <textarea name="notas" value={d.notas} onChange={(e) => poner("notas", e.target.value)} />
        </Campo>
      </Plegable>

      <BarraGuardar resumen={<><b>{d.integrantes.length} {d.integrantes.length === 1 ? "integrante" : "integrantes"}</b>{menores > 0 && ` (${menores} ${menores === 1 ? "menor" : "menores"})`}</>}
        texto={d.id ? "Guardar corrección" : "Guardar hogar"} enviando={enviando} aviso={aviso || (fallo ? FALLO_ZONAS : "")} otro={!d.id} />
    </form>
  );
```

`quitar(n)` borra también los errores del integrante: se deja igual. Los `.integrante .plegable` van dentro de una tarjeta; agregar a `globals.css`: `.integrante .plegable > summary { padding: 6px 14px; min-height: 48px; } .integrante .plegable-contenido { padding: 6px 14px 14px; }`.

- [ ] **Step 3: `FormularioPersona.tsx`**

Importaciones: de lucide solo queda `CheckCircle2`; quitar `useGps`, `useCasa`, `TEXTO_FUENTE`, `MapaPuntosDinamico`, `Paso` y los tipos `Sector, Zona`; agregar

```tsx
import { Campo, SiNo } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, LineaContexto, Plegable, SelectorZona, usePrimerError } from "@/components/ui/Formulario";
import UbicacionCasa from "@/components/ui/UbicacionCasa";
import { FALLO_GUARDAR, FALLO_ZONAS, useTerritorio } from "@/lib/territorio";
```

Los estados `zonas`, `sectores`, `gps`, `casa` y el `useEffect` de carga se reemplazan por

```tsx
  const { zonas, sectores, fallo } = useTerritorio();
  const { formulario, irAlError } = usePrimerError();
  const [vuelta, setVuelta] = useState(0);
```

 Borrar la constante `REVISE`; `quitarError` queda `(c) => setErrores((e) => (e[c] ? { ...e, [c]: undefined } : e))`. `texto` pierde `extra.icono`. `enviar`:

```tsx
  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarPersona(d);
    setErrores(encontrados);
    setAviso("");
    if (Object.keys(encontrados).length) { irAlError(); return; }
    setEnviando(true);
    const db = crearClienteNavegador();
    const fila = aFilaPersona(d);
    const r = personaId
      ? await db.from("personas").update(fila).eq("id", personaId).select("id").single()
      : await db.from("personas").insert(fila).select("id").single();
    setEnviando(false);
    if (r.error || !r.data) { setAviso(FALLO_GUARDAR); return; }
    if (!otro) { alGuardar(r.data.id); return; }
    setD(personaVacia(d.zona_id, cultoId));
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }
```

`return`:

```tsx
  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate>
      {vuelta > 0 && <p className="exito-box" role="status"><CheckCircle2 size={18} /><span>Ficha guardada. Ya puede registrar la siguiente.</span></p>}

      <LineaContexto texto={nombreZona ?? "Elija la zona"} abierta={!d.zona_id}>
        <SelectorZona zonas={permitidas} valor={d.zona_id} nombre={nombreZona} puedeElegir={puedeElegir} error={errores.zona_id} alCambiar={(z) => poner("zona_id", z)} />
      </LineaContexto>

      <section className="tarjeta pila">
        <h2>Datos del amigo</h2>
        {texto("nombre", "Nombre completo")}
        <div className="rejilla-campos">
          {texto("edad", "Edad (opcional)")}
          {texto("telefono", "Teléfono (opcional)", { tipo: "tel", ayuda: "Ej: 300 123 4567" })}
        </div>
      </section>

      <Plegable titulo="Dirección y familia" resumen={d.direccion.trim() || "Opcional"} error={!!(errores.direccion || errores.familia)}
        abierto={!!inicial && !!(inicial.direccion || inicial.familia || inicial.lat !== null)}>
        <CampoDireccion etiqueta="Dirección" ayuda="Ej: Calle 17 # 20-15" valor={d.direccion} error={errores.direccion}
          alCambiar={(v) => poner("direccion", v)} alUbicar={ubicar} />
        <UbicacionCasa zonas={zonas} sectores={sectores} marcador={marcador} alUbicar={(lat, lon) => ubicar(lat, lon)} />
        {area("familia", "Familia")}
      </Plegable>

      <Plegable titulo="Necesidades y oración" resumen={[d.enfermo && "Enfermo", d.pide_oracion && "Pide oración"].filter(Boolean).join(", ") || "Opcional"}
        error={!!errores.peticion} abierto={!!inicial && !!(inicial.calamidad || inicial.enfermo || inicial.pide_oracion)}>
        {area("calamidad", "Necesidad", "Ej: perdió el empleo, falta de alimentos")}
        <div className="rejilla-campos">
          {sino("enfermo", "¿Está enfermo?")}
          {sino("pide_oracion", "¿Pide oración?")}
        </div>
        {d.pide_oracion && area("peticion", "Petición de oración")}
      </Plegable>

      <Plegable titulo="Seguimiento" resumen={d.entrego_vida ? "Se entregó a Cristo" : ETIQUETA_ESTADO[d.estado_seguimiento]}
        abierto={!!inicial && !!(inicial.entrego_vida || inicial.notas)}>
        <div className="rejilla-campos">
          {sino("entrego_vida", "¿Se entregó a Cristo?")}
          <Campo etiqueta="Estado del seguimiento">
            <select name="estado_seguimiento" value={d.estado_seguimiento} onChange={(e) => poner("estado_seguimiento", e.target.value as EstadoSeguimiento)}>
              {Object.entries(ETIQUETA_ESTADO).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
            </select>
          </Campo>
        </div>
        {area("notas", "Notas")}
      </Plegable>

      <BarraGuardar resumen={<b>{d.nombre.trim() || "Nuevo amigo"}</b>} texto={personaId ? "Guardar corrección" : "Guardar ficha"}
        enviando={enviando} aviso={aviso || (fallo ? FALLO_ZONAS : "")} otro={!personaId} />
    </form>
  );
```

con `const nombreZona = zonas.find((z) => z.id === d.zona_id)?.nombre;` antes del `return`. Este formulario también corrige integrantes de un hogar: sus pruebas de `validarPersona` no cambian.

Títulos: `bis/nuevo` → `<h1>Nuevo hogar BIS</h1>`; `amigos/nuevo` → `<h1>Nuevo amigo</h1>` (quitar los íconos importados).

- [ ] **Step 4: Comprobar y guardar**

Run: comprobación web y `npm run build`
Expected: 88 en verde, sin errores nuevos.

```bash
git add -A src
git commit -m "feat(web): hogar BIS y amigo en una sola pantalla" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 8: Jornada en la web

**Files:**
- Modify: `src/components/FormularioReporte.tsx`, `src/app/(app)/nuevo-reporte/page.tsx`, `src/components/ui/Controles.tsx` (borrar `Paso`), `src/app/globals.css`

**Interfaces:**
- Consumes: piezas de la Task 6. Las props del formulario no cambian.

- [ ] **Step 1: Estado**

Importaciones:

```tsx
"use client";
import { useEffect, useMemo, useState, type FormEvent } from "react";
import { CheckCircle2, X } from "lucide-react";
import MapaDinamico from "@/components/MapaDinamico";
import { usePerfil } from "@/components/ContextoPerfil";
import { Campo, ContadorFila, Falta } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, LineaContexto, Plegable, SelectorZona, usePrimerError } from "@/components/ui/Formulario";
import { hoyColombia, textoFecha } from "@/lib/fecha";
import { construirCasos, reporteVacio, validarReporte, type DatosReporte, type Errores } from "@/lib/reporte/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { eligeZona, zonasPermitidas } from "@/lib/roles";
import { FALLO_GUARDAR, FALLO_ZONAS } from "@/lib/territorio";
import { ETIQUETA_DIFICULTAD, type Dificultad, type Manzana, type Zona } from "@/lib/tipos";
```

Estado inicial con fecha de hoy y contadores en cero, en una función que también usa «registrar otro»:

```tsx
  const nuevo = (zona_id: string, fecha_jornada: string): DatosReporte => ({
    ...reporteVacio(), zona_id, fecha_jornada, hogares_visitados: "0", personas_contactadas: "0", personas_aceptan_visita: "0", ninos_alcanzados: "0",
    responsable_nombre: perfil.rol === "usuario" ? "" : perfil.nombre_completo,
    coordinador_nombre: perfil.rol === "usuario" ? "" : perfil.nombre_completo,
  });
  const [d, setD] = useState<DatosReporte>(() => inicial ?? nuevo(perfil.zona_id ?? "", hoyColombia()));
  const { formulario, irAlError } = usePrimerError();
  const [vuelta, setVuelta] = useState(0);
```

La carga de zonas y manzanas se conserva, con `setFalloEnvio(FALLO_ZONAS)` en caso de fallo. `poner` quita el error del campo:

```tsx
  const poner = <K extends keyof DatosReporte>(c: K, v: DatosReporte[K]) => {
    setD((a) => ({ ...a, [c]: v }));
    setErrores((e) => (e[c] ? { ...e, [c]: undefined } : e));
  };
```

`alternar` suma el borrado de su error:

```tsx
  const alternar = useMemo(() => (m: Manzana) => {
    setD((a) => ({ ...a, manzanas: a.manzanas.includes(m.id) ? a.manzanas.filter((x) => x !== m.id) : [...a.manzanas, m.id] }));
    setErrores((e) => ({ ...e, manzanas: undefined }));
  }, []);
```

 En `enviar`: `const otro = esOtro(e);`; si hay errores, `irAlError(); return;` (borrar la búsqueda por `name`); el fallo usa `error.code === "42501" ? "No tiene permiso para corregir este registro." : FALLO_GUARDAR`; al terminar:

```tsx
    if (!otro) { alGuardar(data as string); return; }
    setD(nuevo(d.zona_id, d.fecha_jornada));
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
```

Las funciones `texto` y `area` se simplifican sin íconos; se borran `Campo` y `StarRating` locales y el `<style jsx>`:

```tsx
  const texto = (c: "responsable_nombre" | "coordinador_nombre" | "direccion" | "dificultad_otra", etiqueta: string, ayuda?: string) => (
    <Campo etiqueta={etiqueta} error={errores[c]}><input name={c} placeholder={ayuda} value={d[c]} onChange={(e) => poner(c, e.target.value)} /></Campo>
  );
  const area = (c: "nombres_visita" | "resultado_espiritual" | "descripcion_caso" | "sugerencias", etiqueta: string, ayuda?: string) => (
    <Campo etiqueta={etiqueta} error={errores[c]}><textarea name={c} placeholder={ayuda} value={d[c]} onChange={(e) => poner(c, e.target.value)} /></Campo>
  );
  const contador = (c: "hogares_visitados" | "personas_contactadas" | "personas_aceptan_visita" | "ninos_alcanzados", etiqueta: string) => (
    <ContadorFila nombre={c} etiqueta={etiqueta} valor={d[c]} alCambiar={(v) => poner(c, v)} error={errores[c]} />
  );
  const casilla = (c: "caso_enfermo" | "caso_sordo" | "caso_consejeria" | "evangelismo_ninos", etiqueta: string) => (
    <label className={`casilla ${d[c] ? "casilla-activa" : ""}`}>
      <input type="checkbox" name={c} checked={d[c]} onChange={(e) => poner(c, e.target.checked)} /><span>{etiqueta}</span>
    </label>
  );
  const zonaActual = zonas.find((z) => z.id === d.zona_id);
  const casos = [d.caso_enfermo, d.caso_sordo, d.caso_consejeria].filter(Boolean).length;
```

- [ ] **Step 2: `return`**

```tsx
  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate>
      {vuelta > 0 && <p className="exito-box" role="status"><CheckCircle2 size={18} /><span>Jornada guardada. Ya puede registrar la siguiente.</span></p>}

      <LineaContexto texto={`${textoFecha(d.fecha_jornada)}, ${zonaActual?.nombre ?? "elija la zona"}`} abierta={!d.zona_id}>
        <Campo etiqueta="Fecha de la jornada" error={errores.fecha_jornada}>
          <input name="fecha_jornada" type="date" value={d.fecha_jornada} onChange={(e) => poner("fecha_jornada", e.target.value)} />
        </Campo>
        <SelectorZona zonas={zonasPermitidas(perfil, zonas)} valor={d.zona_id} nombre={zonaActual?.nombre} puedeElegir={puedeElegir && !reporteId} error={errores.zona_id}
          alCambiar={(zona_id) => { setD((a) => ({ ...a, zona_id, manzanas: [] })); setErrores((e) => ({ ...e, zona_id: undefined })); }} />
      </LineaContexto>

      <section className="tarjeta pila campo">
        <h2>Manzanas trabajadas</h2>
        {d.zona_id ? (
          <>
            <p className="tenue">Toque en el mapa las manzanas evangelizadas.</p>
            <MapaDinamico zonas={zonasVisibles} manzanas={manzanasZona} estados={sinEstados} seleccion={seleccion} alTocar={alternar} />
          </>
        ) : <p className="tenue">Primero elija la zona, arriba en «Cambiar».</p>}
        {manzanasElegidas.length > 0 && (
          <div className="fila">
            {manzanasElegidas.map((m) => (
              <span key={m.id} className="chip-manzana">{m.codigo}
                <button type="button" onClick={() => alternar(m)} aria-label={`Quitar la manzana ${m.codigo}`}><X size={16} /></button>
              </span>
            ))}
          </div>
        )}
        <Falta>{errores.manzanas}</Falta>
      </section>

      <section className="tarjeta pila">
        <h2>Resultado</h2>
        <div>
          {contador("hogares_visitados", "Hogares visitados")}
          {contador("personas_contactadas", "Personas contactadas")}
          {contador("personas_aceptan_visita", "Aceptaron otra visita")}
        </div>
        {area("resultado_espiritual", "Resultado espiritual", "Testimonios, oraciones o decisiones")}
        <div className="campo">
          <span id="receptividad">Receptividad del sector (1 baja, 5 alta)</span>
          <div className="escala" role="group" aria-labelledby="receptividad">
            {["1", "2", "3", "4", "5"].map((n) => (
              <button key={n} type="button" aria-pressed={d.receptividad === n} onClick={() => poner("receptividad", n)}>{n}</button>
            ))}
          </div>
          <Falta>{errores.receptividad}</Falta>
        </div>
        <Campo etiqueta="Dificultades encontradas" error={errores.dificultad}>
          <select name="dificultad" value={d.dificultad} onChange={(e) => poner("dificultad", e.target.value as Dificultad | "")}>
            <option value="">Seleccione...</option>
            {Object.entries(ETIQUETA_DIFICULTAD).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
          </select>
        </Campo>
        {d.dificultad === "otra" && texto("dificultad_otra", "Describa la dificultad")}
      </section>

      <Plegable titulo="Responsable y coordinador" resumen={d.responsable_nombre.trim() || "Falta"}
        abierto={!d.responsable_nombre || !d.coordinador_nombre} error={!!(errores.responsable_nombre || errores.coordinador_nombre)}>
        <div className="rejilla-campos">
          {texto("responsable_nombre", "Nombre del responsable")}
          {texto("coordinador_nombre", "Nombre del coordinador de zona")}
        </div>
      </Plegable>

      <Plegable titulo="Visitas y dirección" resumen={d.nombres_visita.trim() || d.direccion.trim() || "Opcional"}
        abierto={!!inicial && !!(inicial.nombres_visita || inicial.direccion)}>
        {area("nombres_visita", "Nombres de quienes aceptaron visita", "Nombres y teléfonos o direcciones")}
        {texto("direccion", "Dirección o referencia del sector", "Ej: Calle 16 con Cra 20")}
      </Plegable>

      <Plegable titulo="Casos especiales" resumen={casos ? `${casos} ${casos === 1 ? "marcado" : "marcados"}` : "Opcional"} error={!!errores.descripcion_caso}
        abierto={!!inicial && (inicial.caso_enfermo || inicial.caso_sordo || inicial.caso_consejeria)}>
        {casilla("caso_enfermo", "Persona enferma que requiere visita")}
        {casilla("caso_sordo", "Persona sorda, para el ministerio de señas")}
        {casilla("caso_consejeria", "Consejería o visitación especial")}
        {casos > 0 && area("descripcion_caso", "Describa brevemente el caso")}
      </Plegable>

      <Plegable titulo="Evangelismo a niños" resumen={d.evangelismo_ninos ? `${d.ninos_alcanzados || 0} niños` : "Opcional"} error={!!errores.ninos_alcanzados}
        abierto={!!inicial?.evangelismo_ninos}>
        {casilla("evangelismo_ninos", "Se realizó evangelismo a niños")}
        {d.evangelismo_ninos && contador("ninos_alcanzados", "Niños alcanzados (aproximado)")}
      </Plegable>

      <Plegable titulo="Sugerencias" abierto={!!inicial?.sugerencias} resumen={d.sugerencias.trim() || "Opcional"}>
        {area("sugerencias", "Sugerencias para el trabajo en esta zona")}
      </Plegable>

      <BarraGuardar resumen={<b>{manzanasElegidas.length} {manzanasElegidas.length === 1 ? "manzana" : "manzanas"}</b>}
        texto={reporteId ? "Guardar corrección" : "Guardar jornada"} enviando={enviando} aviso={falloEnvio} otro={!reporteId} />
    </form>
  );
```

`nuevo-reporte/page.tsx`: título `<h1>Nueva jornada de evangelismo</h1>`; el enlace «Volver a reportes» pasa a `className="boton fantasma"`.

- [ ] **Step 3: CSS**

Agregar `.escala` y borrar lo que ya no se usa (`.formulario-con-resumen`, `.resumen*`, `.paso*`, `.barra-flotante-accion`, `.integrante legend .paso-numero`); en `Controles.tsx`, borrar `Paso`.

```css
.escala { display: grid; grid-template-columns: repeat(5, 1fr); gap: 8px; }
.escala button { min-height: 50px; border-radius: 12px; border: 1.5px solid var(--linea-fuerte); background: var(--superficie); color: var(--texto); font: inherit; font-size: 1.1rem; font-weight: 700; cursor: pointer; }
.escala button[aria-pressed="true"] { background: var(--azul); border-color: var(--azul); color: var(--marca-texto); }
```

- [ ] **Step 4: Comprobar y guardar**

Run: comprobación web; `npm run build`; `grep -rnE "className=\"(resumen|paso|barra-flotante)|<Paso" src`
Expected: 88 en verde; `grep` sin resultados.

```bash
git add -A src
git commit -m "feat(web): jornada de evangelismo en una sola pantalla" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 9: Piezas de formulario y culto en la app

**Files:**
- Create: `movil/lib/ui/formulario.dart`, `movil/test/formulario_test.dart`
- Modify: `movil/lib/ui/campos.dart`, `movil/lib/datos/reglas.dart`, `movil/lib/datos/repositorio.dart`, `movil/lib/pantallas/formulario_culto.dart`
- Test: `movil/test/reglas_test.dart`

**Interfaces:**
- Produces:
  - `typedef CasaReciente = ({String direccion, String dueno, LatLng punto})`; `List<CasaReciente> casasRecientes(List<Map<String, dynamic>> filas, {int tope = 8})`; `String textoFecha(String iso, {String? hoy})`; `const meses`
  - `Repositorio.casasDeCultos(String zona): Future<List<CasaReciente>>`
  - `PuntoError(String? error, {required Widget child})` en `campos.dart`; `void irAlPrimerError(BuildContext)`
  - `FormularioUnico({titulo, hijos, resumen, textoGuardar, enviando, guardar, guardarOtro, vuelta})`
  - `Plegable({titulo, resumen, abierto, conError, hijos})`, `LineaContexto({texto, abierta, conError, hijos})`, `CasasRecientes({casas, elegida, alElegir})`

- [ ] **Step 1: Pruebas que fallan**

Agregar a `movil/test/reglas_test.dart` (dentro de `main`):

```dart
  test('casas recientes: una por dirección, la más reciente primero y con tope', () {
    Map<String, dynamic> f(String d, [String? dueno]) => {'direccion': d, 'dueno_casa': dueno, 'lat': 10.4, 'lon': -73.2};
    final r = casasRecientes([f('Calle 18B # 19-30', 'Rosa'), f('Carrera 21 # 17-08'), f('calle 18b  # 19-30', 'Otra')]);
    expect(r.map((c) => (c.direccion, c.dueno)), [('Calle 18B # 19-30', 'Rosa'), ('Carrera 21 # 17-08', '')]);
    expect(casasRecientes([for (var n = 0; n < 20; n++) f('Calle $n')]), hasLength(8));
  });

  test('la fecha se escribe en palabras y dice si es hoy', () {
    expect(textoFecha('2026-12-22', hoy: '2026-12-22'), 'Hoy, martes 22 de diciembre');
    expect(textoFecha('2026-12-16', hoy: '2026-12-22'), 'Miércoles 16 de diciembre');
    expect(textoFecha('2025-12-31', hoy: '2026-12-22'), 'Miércoles 31 de diciembre de 2025');
  });
```

`movil/test/formulario_test.dart`:

```dart
import 'package:evangelismo_ipuc/ui/campos.dart';
import 'package:evangelismo_ipuc/ui/formulario.dart';
import 'package:evangelismo_ipuc/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Formulario de prueba: un campo arriba, mucho espacio y uno opcional plegado al final.
class _Prueba extends StatefulWidget {
  const _Prueba({this.alGuardar});
  final VoidCallback? alGuardar;
  @override
  State<_Prueba> createState() => _PruebaState();
}

class _PruebaState extends State<_Prueba> {
  final _telefono = TextEditingController(text: 'x');
  String? _error;
  int _vuelta = 0;

  void _guardar({bool otro = false}) {
    if (_telefono.text == 'x') {
      setState(() => _error = 'Teléfono de 7 a 10 dígitos');
      irAlPrimerError(context);
      return;
    }
    widget.alGuardar?.call();
    if (otro) setState(() { _vuelta++; _telefono.clear(); });
  }

  @override
  Widget build(BuildContext context) => FormularioUnico(
        titulo: 'Prueba', resumen: '20 personas', textoGuardar: 'Guardar culto', enviando: false, vuelta: _vuelta,
        guardar: _guardar, guardarOtro: () => _guardar(otro: true),
        hijos: [
          const SizedBox(height: 1200),
          Plegable(titulo: 'Contacto', conError: _error != null, hijos: [
            Campo('Teléfono', _telefono, error: _error, alCambiar: () => setState(() => _error = null)),
          ]),
        ],
      );
}

void main() {
  Future<void> montar(WidgetTester t, Widget w, {double letra = 1}) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)), child: h!),
      home: w,
    ));
  }

  testWidgets('al faltar algo abre lo plegado y baja hasta el campo', (t) async {
    await montar(t, const _Prueba());
    expect(find.text('Teléfono'), findsNothing);
    await t.tap(find.text('Guardar culto'));
    await t.pumpAndSettle();
    expect(find.text('Teléfono de 7 a 10 dígitos').hitTestable(), findsOneWidget);
    // Al corregirlo se quita el error y la parte sigue abierta.
    await t.enterText(find.byType(TextField), '3001234567');
    await t.pumpAndSettle();
    expect(find.text('Teléfono de 7 a 10 dígitos'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('guardar y registrar otro vuelve arriba con las partes cerradas', (t) async {
    var guardados = 0;
    await montar(t, _Prueba(alGuardar: () => guardados++));
    await t.tap(find.text('Guardar culto'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '3001234567');
    await t.pump();
    await t.tap(find.text('Guardar y registrar otro'));
    await t.pumpAndSettle();
    expect(guardados, 1);
    expect(find.byType(TextField), findsNothing);
    expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, 0);
  });

  testWidgets('cabe en un celular angosto con letra grande', (t) async {
    await montar(t, const _Prueba(), letra: 1.3);
    expect(t.takeException(), isNull);
  });

  testWidgets('el contador suma, resta sin bajar de cero y deja escribir', (t) async {
    final c = TextEditingController(text: '0');
    await montar(t, Scaffold(body: Contador('Hermanos', c)), letra: 1.3);
    await t.tap(find.bySemanticsLabel('Sumar uno a Hermanos'));
    await t.pump();
    expect(c.text, '1');
    await t.enterText(find.byType(TextField), '12');
    await t.pump();
    await t.tap(find.bySemanticsLabel('Restar uno a Hermanos'));
    expect(c.text, '11');
    expect(t.takeException(), isNull);
  });
}
```

- [ ] **Step 2: Ver que fallan**

Run: `flutter test test/formulario_test.dart test/reglas_test.dart`
Expected: FAIL de compilación (`ui/formulario.dart`, `casasRecientes`, `textoFecha`).

- [ ] **Step 3: `reglas.dart` y `repositorio.dart`**

Al final de `reglas.dart`:

```dart
const meses = ['', 'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

/// «Hoy, martes 22 de diciembre» o «Miércoles 16 de diciembre». El año solo aparece si no es el actual.
String textoFecha(String iso, {String? hoy}) {
  final d = DateTime.parse(iso), actual = hoy ?? hoyIso();
  final texto = '${dias[d.weekday]} ${d.day} de ${meses[d.month]}';
  if (iso == actual) return 'Hoy, ${texto[0].toLowerCase()}${texto.substring(1)}';
  return iso.substring(0, 4) == actual.substring(0, 4) ? texto : '$texto de ${d.year}';
}

typedef CasaReciente = ({String direccion, String dueno, LatLng punto});

/// Casas distintas donde ya hubo culto. Las filas vienen de la más reciente a la más antigua.
List<CasaReciente> casasRecientes(List<Map<String, dynamic>> filas, {int tope = 8}) {
  final vistas = <String>{};
  final casas = <CasaReciente>[];
  for (final f in filas) {
    final direccion = (f['direccion'] as String).trim();
    if (direccion.isEmpty || !vistas.add(normalizar(direccion).replaceAll(RegExp(r'\s+'), ' '))) continue;
    casas.add((direccion: direccion, dueno: (f['dueno_casa'] as String?) ?? '', punto: LatLng((f['lat'] as num).toDouble(), (f['lon'] as num).toDouble())));
    if (casas.length == tope) break;
  }
  return casas;
}
```

En `inicio.dart`, borrar `_meses` y `_dias` y usar `final fecha = textoFecha(hoyIso()).replaceFirst('Hoy, ', '');` (importar `reglas.dart`).

En `Repositorio`, después de `nombresConocidos`:

```dart
  /// Casas donde ya hubo culto en la zona, para no volver a escribir la dirección ni marcar el punto.
  Future<List<CasaReciente>> casasDeCultos(String zona) async => casasRecientes(await db
      .from('cultos').select('direccion,dueno_casa,lat,lon').eq('zona_id', zona).order('fecha', ascending: false).limit(200));
```

- [ ] **Step 4: `campos.dart`**

Agregar, y envolver con `PuntoError` el widget que devuelve `build` en `Campo`, `Contador`, `SelectorZona` (rama con desplegable), `Desplegable`, `SelectorFecha` y `BotonUbicacion` (`PuntoError(error, child: …lo que ya devuelve…)`):

```dart
/// Marca dónde está un campo que puede tener error, para que [irAlPrimerError] lo encuentre.
class PuntoError extends StatelessWidget {
  const PuntoError(this.error, {super.key, required this.child});
  final String? error;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// Baja hasta el primer campo con error dentro de [raiz]. Espera al siguiente cuadro, cuando lo plegado ya se abrió.
void irAlPrimerError(BuildContext raiz) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!raiz.mounted) return;
      Element? primero;
      void buscar(Element e) {
        if (primero != null) return;
        final w = e.widget;
        if (w is PuntoError && w.error != null) {
          primero = e;
        } else {
          e.visitChildren(buscar);
        }
      }

      raiz.visitChildElements(buscar);
      if (primero != null) Scrollable.ensureVisible(primero!, alignment: 0.2, duration: const Duration(milliseconds: 250));
    });
```

`Contador.build` en una línea, con botones redondos de 48:

```dart
  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    Widget boton(IconData icono, String nombre, VoidCallback? accion) => Semantics(
          button: true,
          enabled: accion != null,
          label: '$nombre a $etiqueta',
          child: Material(
            color: esquema.secondaryContainer.withValues(alpha: accion == null ? 0.45 : 1),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: accion, child: SizedBox.square(dimension: 48, child: Icon(icono, color: esquema.primary.withValues(alpha: accion == null ? 0.4 : 1)))),
          ),
        );
    return PuntoError(
      error,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListenableBuilder(
            listenable: control,
            builder: (context, _) => Row(children: [
              Expanded(child: Text(etiqueta, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
              boton(Icons.remove, 'Restar uno', _n > 0 ? () => _poner(_n - 1) : null),
              SizedBox(
                width: 72,
                child: TextField(
                  controller: control,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                  onTap: () => control.selection = TextSelection(baseOffset: 0, extentOffset: control.text.length),
                  onChanged: (_) => alCambiar?.call(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    hintText: '0', filled: false, isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, errorBorder: InputBorder.none,
                  ),
                ),
              ),
              boton(Icons.add, 'Sumar uno', () => _poner(_n + 1)),
            ]),
          ),
          if (error != null) Text(error!, style: TextStyle(color: esquema.error, fontSize: 12.5)),
        ]),
      ),
    );
  }
```

`Seccion` pierde el recuadro de color del ícono: el `Row` del encabezado queda solo con `Expanded(Column(título, detalle))`, y el título lleva `fontFamily: letraTitulo, fontSize: 18, fontWeight: FontWeight.w600` (importar `tema.dart`). El parámetro `icono` se conserva porque `detalle.dart` lo usa: mostrarlo a la derecha, `Icon(icono, color: Colores.tenue, size: 20)`.

- [ ] **Step 5: `movil/lib/ui/formulario.dart`**

```dart
import 'package:flutter/material.dart';

import '../datos/reglas.dart';
import 'tema.dart';

/// Formulario en una sola pantalla con los botones de guardar siempre a la vista, también con el teclado abierto.
class FormularioUnico extends StatelessWidget {
  const FormularioUnico({
    super.key,
    required this.titulo,
    required this.hijos,
    required this.resumen,
    required this.textoGuardar,
    required this.enviando,
    required this.guardar,
    this.guardarOtro,
    this.vuelta = 0,
  });
  final String titulo;
  final List<Widget> hijos;
  final String resumen;
  final String textoGuardar;
  final bool enviando;
  final VoidCallback guardar;
  /// Guarda y deja el formulario listo para otro. null al corregir.
  final VoidCallback? guardarOtro;
  /// Cambia al registrar otro: el contenido se crea de nuevo, arriba y con lo opcional cerrado.
  final int vuelta;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(titulo),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(72, 48)),
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Cerrar'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(vuelta),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
          ),
        ),
        Container(
          decoration: BoxDecoration(color: esquema.surface, border: Border(top: BorderSide(color: esquema.outlineVariant))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(resumen, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: letraTitulo, fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(children: [
                  if (guardarOtro != null) ...[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                        onPressed: enviando ? null : guardarOtro,
                        child: const Text('Guardar y registrar otro', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.1)),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                      onPressed: enviando ? null : guardar,
                      child: Text(enviando ? 'Guardando...' : textoGuardar, textAlign: TextAlign.center),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Parte opcional del formulario. [abierto] cuenta solo al aparecer; con [conError] se abre sola y queda abierta.
class Plegable extends StatefulWidget {
  const Plegable({super.key, required this.titulo, required this.hijos, this.resumen = 'Opcional', this.abierto = false, this.conError = false});
  final String titulo;
  final String resumen;
  final bool abierto;
  final bool conError;
  final List<Widget> hijos;
  @override
  State<Plegable> createState() => _PlegableState();
}

class _PlegableState extends State<Plegable> {
  late bool _abierto = widget.abierto;

  @override
  void didUpdateWidget(Plegable anterior) {
    super.didUpdateWidget(anterior);
    if (widget.conError) _abierto = true;
  }

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            button: true,
            expanded: _abierto,
            child: InkWell(
              onTap: () => setState(() => _abierto = !_abierto),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(children: [
                    Flexible(flex: 3, child: Text(widget.titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: Text(widget.resumen, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: const TextStyle(color: Colores.tenue)),
                    ),
                    Icon(_abierto ? Icons.expand_less : Icons.expand_more, color: Colores.tenue),
                  ]),
                ),
              ),
            ),
          ),
          if (_abierto)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.hijos),
            ),
        ]),
      );
}

/// «Hoy, martes 22 de diciembre, Zona 3» con Cambiar, que muestra los campos de fecha y zona.
class LineaContexto extends StatelessWidget {
  const LineaContexto({super.key, required this.texto, required this.hijos, this.abierta = false, this.conError = false});
  final String texto;
  final bool abierta;
  final bool conError;
  final List<Widget> hijos;
  @override
  Widget build(BuildContext context) => Plegable(titulo: texto, resumen: 'Cambiar', abierto: abierta, conError: conError, hijos: hijos);
}

/// Casas donde ya hubo culto: tocar una llena dirección, dueño y punto del mapa.
class CasasRecientes extends StatelessWidget {
  const CasasRecientes({super.key, required this.casas, required this.elegida, required this.alElegir});
  final List<CasaReciente> casas;
  final String elegida;
  final ValueChanged<CasaReciente> alElegir;

  @override
  Widget build(BuildContext context) {
    if (casas.isEmpty) return const SizedBox();
    final esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Casas recientes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final c in casas)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    foregroundColor: esquema.onSurface,
                    backgroundColor: c.direccion == elegida ? esquema.secondaryContainer : null,
                    side: BorderSide(color: c.direccion == elegida ? esquema.primary : esquema.outlineVariant, width: 1.5),
                  ),
                  onPressed: () => alElegir(c),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.direccion),
                    if (c.dueno.isNotEmpty) Text(c.dueno, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Colores.tenue)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
```

- [ ] **Step 6: `formulario_culto.dart`**

Importar `../ui/formulario.dart` en vez de `../ui/pasos.dart`. Agregar los estados y la carga de casas:

```dart
  List<CasaReciente> _casas = const [];
  int _vuelta = 0;

  Future<void> _cargarCasas() async {
    final zona = _zona;
    if (zona == null || _corrigiendo) return;
    try {
      final c = await widget.sesion.repo.casasDeCultos(zona);
      if (mounted && zona == _zona) setState(() => _casas = c);
    } catch (_) {
      // Sin conexión: la dirección se escribe igual.
    }
  }

  void _elegirCasa(CasaReciente c) {
    _direccion.text = c.direccion;
    _dueno.text = c.dueno;
    setState(() {
      _ubicacion = c.punto;
      _precision = null;
      _aviso = null;
      _errores = {..._errores}..remove('direccion')..remove('ubicacion');
    });
  }

  /// Deja el formulario listo para otro culto con la misma fecha y zona.
  void _limpiar() {
    for (final c in [_direccion, _dueno, _ofrenda, _observaciones]) {
      c.clear();
    }
    for (final c in [_hermanos, _amigos, _ninos]) {
      c.text = '0';
    }
    setState(() {
      _asistentes.clear();
      _ubicacion = null;
      _precision = null;
      _aviso = null;
      _enfermos = _seOro = false;
      _errores = {};
      _vuelta++;
    });
    _cargarCasas();
    _cargarConocidos();
  }
```

`initState` llama también a `_cargarCasas()`; `_cambiarZona` pone `_casas = const []` en su `setState` y llama a `_cargarCasas()`. `_validar` queda sin pasos:

```dart
  bool _validar() {
    final e = validarCulto(zonaId: _zona, fecha: _fecha, direccion: _direccion.text, ubicacion: _ubicacion,
        hermanosSinNombre: _hermanos.text, amigosSinNombre: _amigos.text, ninos: _ninos.text, ofrenda: _ofrenda.text, asistentes: _asistentes);
    setState(() => _errores = e);
    if (e.isNotEmpty) irAlPrimerError(context);
    return e.isEmpty;
  }
```

`_guardar` pasa a `Future<void> _guardar({bool otro = false})`: empieza con `if (!_validar()) return;` y tras guardar:

```dart
      if (!mounted) return;
      if (otro) {
        avisar(context, 'Culto guardado. Ya puede registrar el siguiente.');
        _limpiar();
      } else {
        avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Culto guardado. Ya aparece en el mapa.');
        Navigator.of(context).pop(true);
      }
```

En `_filaAsistente`, envolver el `Row` en `PuntoError(_errores['a$n.telefono'], child: …)`. `build` queda:

```dart
  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final hermanos = _asistentes.where((a) => a.tipo == 'hermano').toList();
    final amigos = _asistentes.where((a) => a.tipo == 'amigo').toList();
    final zona = s.nombreZona(_zona);
    final r = widget.registro;
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir culto' : 'Nuevo culto',
      resumen: '$_total ${_total == 1 ? 'persona' : 'personas'}',
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar culto',
      enviando: _enviando,
      vuelta: _vuelta,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        LineaContexto(
          texto: '${textoFecha(_fecha)}, ${zona.isEmpty ? 'elija la zona' : zona}',
          abierta: _zona == null,
          conError: _errores.containsKey('fecha') || _errores.containsKey('zona'),
          hijos: [
            SelectorFecha(etiqueta: 'Fecha del culto', valor: _fecha, error: _errores['fecha'], alCambiar: (f) => setState(() { _fecha = f; _errores.remove('fecha'); })),
            SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona, error: _errores['zona'], alCambiar: _cambiarZona),
          ],
        ),
        Seccion('La casa', [
          CasasRecientes(casas: _casas, elegida: _direccion.text, alElegir: _elegirCasa),
          Campo('Dirección de la casa', _direccion, foco: _focoDireccion, error: _errores['direccion'], ayuda: 'Ej: Calle 18B # 19-30', alCambiar: () => _quitar('direccion')),
          BotonDireccion(direccion: _direccion, buscar: s.repo.ubicarDireccion, hayPunto: _ubicacion != null, foco: _focoDireccion, alUbicar: (p) => _ubicar(p, null)),
          BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, error: _errores['ubicacion']),
          MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) => _ubicar(p, null), alto: 200),
          if (_aviso != null) Aviso(_aviso!, bien: false),
        ]),
        Seccion('Asistencia y ofrenda', [
          Contador(hermanos.isEmpty ? 'Hermanos' : 'Hermanos sin nombre', _hermanos, error: _errores['hermanos'], alCambiar: () => _quitar('hermanos')),
          Contador(amigos.isEmpty ? 'Amigos' : 'Amigos sin nombre', _amigos, error: _errores['amigos'], alCambiar: () => _quitar('amigos')),
          Contador('Niños', _ninos, error: _errores['ninos'], alCambiar: () => _quitar('ninos')),
          const SizedBox(height: 10),
          Campo('Ofrenda (pesos)', _ofrenda, numero: true, ayuda: 'Ej: 50000', error: _errores['ofrenda'], alCambiar: () => _quitar('ofrenda')),
        ]),
        Plegable(
          titulo: 'Nombres de asistentes',
          resumen: _asistentes.isEmpty ? 'Opcional' : '${_asistentes.length}',
          abierto: _asistentes.isNotEmpty,
          conError: _errores.keys.any(claveAsistente.hasMatch),
          hijos: [
            _NuevoNombre(etiqueta: 'Nombre del hermano', conocidos: _conocidos.hermanos, excluir: [for (final a in hermanos) a.nombre],
                alAgregar: (nombre, _) => _agregar('hermano', nombre, '')),
            for (final a in hermanos) _filaAsistente(a),
            _NuevoNombre(etiqueta: 'Nombre del amigo', conocidos: _conocidos.amigos, excluir: [for (final a in amigos) a.nombre],
                alAgregar: (nombre, telefono) => _agregar('amigo', nombre, telefono)),
            for (final a in amigos) _filaAsistente(a),
          ],
        ),
        Plegable(
          titulo: 'Dueño de la casa',
          resumen: _dueno.text.trim().isEmpty ? 'Opcional' : _dueno.text.trim(),
          abierto: _corrigiendo && _dueno.text.isNotEmpty,
          hijos: [Campo('Nombre del dueño', _dueno, ayuda: 'Ej: Hna. Rosa Pérez', alCambiar: () => setState(() {}))],
        ),
        Plegable(
          titulo: 'Enfermos y observaciones',
          resumen: _enfermos ? 'Hubo enfermos' : _observaciones.text.trim().isEmpty ? 'Opcional' : 'Con observaciones',
          abierto: r != null && (r['hubo_enfermos'] == true || r['observaciones'] != null),
          hijos: [
            SiNo('¿Hubo personas enfermas?', _enfermos, (v) => setState(() { _enfermos = v; if (!v) _seOro = false; })),
            if (_enfermos) SiNo('¿Se oró por ellas?', _seOro, (v) => setState(() => _seOro = v)),
            Campo('Observaciones', _observaciones, lineas: 3, alCambiar: () => setState(() {})),
          ],
        ),
      ],
    );
  }
```

`Seccion` recibe el título y la lista como posicionales (`Seccion('La casa', [ … ])`), igual que hoy.

- [ ] **Step 7: Comprobar y guardar**

Run: `flutter test; flutter analyze`
Expected: todo en verde (6 pruebas nuevas), sin avisos nuevos.

```bash
git add movil
git commit -m "feat(app): culto en una sola pantalla con casas recientes" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 10: Hogar BIS, amigo y jornada en la app

**Files:**
- Modify: `movil/lib/pantallas/formulario_hogar.dart`, `movil/lib/pantallas/formulario_persona.dart`, `movil/lib/pantallas/formulario_reporte.dart`, `movil/lib/ui/tema.dart`
- Delete: `movil/lib/ui/pasos.dart`

**Interfaces:**
- Consumes: Task 9.

- [ ] **Step 1: Lo común a los tres**

En cada formulario: importar `../ui/formulario.dart` en vez de `../ui/pasos.dart`; agregar `int _vuelta = 0;`; `_guardar({bool otro = false})` empieza con `if (!_validar()) return;`; y `_validar` termina así, en vez de filtrar por paso:

```dart
    setState(() => _errores = e);
    if (e.isNotEmpty) irAlPrimerError(context);
    return e.isEmpty;
```

(firma `bool _validar()`; en el hogar conserva `_sincronizar();` al comienzo). Tras guardar, el mismo `if (otro) { avisar(…siguiente…); _limpiar(); } else { …lo de hoy… }` de la Task 9, con los textos `Hogar guardado. Ya puede registrar el siguiente.`, `Ficha guardada. Ya puede registrar la siguiente.` y `Jornada guardada. Ya puede registrar la siguiente.`

- [ ] **Step 2: `formulario_hogar.dart`**

```dart
  void _limpiar() {
    for (final c in _c.values) {
      c.clear();
    }
    setState(() {
      _integrantes..clear()..add(Integrante());
      _textos..clear()..add(_controles());
      _ubicacion = null;
      _precision = null;
      _oracion = _autorizacion = false;
      _estado = 'nuevo';
      _errores = {};
      _vuelta++;
    });
  }
```

En `_integrante(n)`: la tarjeta pierde el color (`color: Theme.of(context).colorScheme.surface`), el `CircleAvatar` del número se quita y, desde `Campo('Teléfono (opcional)'…)` hasta el final de la ficha del niño, todo pasa a:

```dart
          Plegable(
            key: ObjectKey(i),
            titulo: 'Más datos',
            resumen: i.esMenor ? 'Colegio, salud' : 'Teléfono, oración',
            abierto: i.id != null && (i.enfermo || i.pideOracion || i.entregoVida || i.telefono.isNotEmpty || i.colegio.isNotEmpty || i.salud.isNotEmpty),
            conError: err('telefono') != null || err('peticion') != null,
            hijos: [
              Campo('Teléfono', t['telefono']!, teclado: TextInputType.phone, error: err('telefono'), alCambiar: () => limpiar('telefono')),
              SiNo('¿Está enfermo?', i.enfermo, (v) => setState(() => i.enfermo = v)),
              SiNo('¿Pide oración?', i.pideOracion, (v) => setState(() => i.pideOracion = v)),
              if (i.pideOracion) Campo('Petición de oración', t['peticion']!, error: err('peticion'), alCambiar: () => limpiar('peticion')),
              SiNo('¿Se entregó a Cristo?', i.entregoVida, (v) => setState(() => i.entregoVida = v)),
              Desplegable('Seguimiento', i.estado, estadosSeguimiento, (v) => setState(() => i.estado = v ?? 'nuevo')),
              if (i.esMenor) ...[
                const Etiqueta('Ficha del niño (BIS niños)'),
                Campo('Colegio', t['colegio']!),
                Row(children: [
                  Expanded(child: Campo('Grado', t['grado']!, ayuda: 'Ej: 3°')),
                  const SizedBox(width: 10),
                  Expanded(child: Campo('Talla de ropa', t['talla']!)),
                ]),
                Campo('Salud o necesidades especiales', t['salud']!, ayuda: 'Ej: asma, necesita lentes'),
                SiNo('¿Va a la escuela dominical?', i.escuelaDominical, (v) => setState(() => i.escuelaDominical = v)),
              ],
            ],
          ),
```

`build` (se borra `camposIntegrantes`; `campo` y `menores` se conservan):

```dart
    final zona = s.nombreZona(_zona);
    final r = widget.registro;
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir hogar' : 'Nuevo hogar BIS',
      resumen: '${_integrantes.length} ${_integrantes.length == 1 ? 'integrante' : 'integrantes'}${menores == 0 ? '' : ' ($menores ${menores == 1 ? 'menor' : 'menores'})'}',
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar hogar',
      enviando: _enviando,
      vuelta: _vuelta,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        LineaContexto(texto: zona.isEmpty ? 'Elija la zona' : zona, abierta: _zona == null, conError: _errores.containsKey('zona'), hijos: [
          SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona, error: _errores['zona'], alCambiar: (z) => setState(() { _zona = z; _errores.remove('zona'); })),
        ]),
        Seccion('El hogar', [
          campo('familia', 'Familia', ayuda: 'Ej: Familia Pérez Gómez'),
          campo('direccion', 'Dirección', ayuda: 'Ej: Calle 17 # 20-15', foco: _focoDireccion),
          BotonDireccion(direccion: _c['direccion']!, buscar: s.repo.ubicarDireccion, hayPunto: _ubicacion != null, foco: _focoDireccion, alUbicar: (p) => _ubicar(p, null)),
          BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, opcional: true),
          MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) => _ubicar(p, null), alto: 200),
        ]),
        Seccion('Integrantes de la familia', detalle: 'Todos los que viven en el hogar, incluidos los niños', [
          PuntoError(_errores['integrantes'],
              child: _errores['integrantes'] == null ? const SizedBox() : Text(_errores['integrantes']!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          for (var n = 0; n < _integrantes.length; n++) _integrante(n),
          OutlinedButton.icon(onPressed: _agregar, icon: const Icon(Icons.person_add), label: const Text('Agregar integrante')),
        ]),
        if (menores > 0)
          Seccion('Autorización para los menores', detalle: '$menores ${menores == 1 ? 'menor' : 'menores'} de edad en el hogar', [
            PuntoError(_errores['autorizacion'],
                child: Casilla('El adulto responsable autorizó que la iglesia guarde los datos de los menores de este hogar para su acompañamiento espiritual y social (Ley 1581 de 2012).',
                    _autorizacion, (v) => setState(() { _autorizacion = v; _errores.remove('autorizacion'); }))),
            if (_errores['autorizacion'] != null) Text(_errores['autorizacion']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
        Plegable(
          titulo: 'Contacto del hogar',
          resumen: _t('telefono').isNotEmpty ? _t('telefono') : _t('atendio').isNotEmpty ? _t('atendio') : 'Opcional',
          abierto: r != null && (r['telefono'] != null || r['atendio'] != null),
          conError: _errores.containsKey('telefono'),
          hijos: [campo('telefono', 'Teléfono del hogar', teclado: TextInputType.phone), campo('atendio', 'Quién recibió la visita', ayuda: 'Ej: la abuela, señora Carmen')],
        ),
        Plegable(
          titulo: 'Necesidad y seguimiento',
          resumen: _oracion ? 'Pide oración' : _t('calamidad').isNotEmpty ? _t('calamidad') : 'Opcional',
          abierto: r != null && (r['calamidad'] != null || r['pide_oracion'] == true || r['notas'] != null),
          conError: _errores.containsKey('peticion'),
          hijos: [
            campo('calamidad', 'Calamidad o necesidad', lineas: 3, ayuda: 'Ej: perdieron la casa en la creciente'),
            SiNo('¿El hogar pide oración?', _oracion, (v) => setState(() => _oracion = v)),
            if (_oracion) campo('peticion', 'Petición del hogar', lineas: 2),
            Desplegable('Seguimiento del hogar', _estado, estadosSeguimiento, (v) => setState(() => _estado = v ?? 'nuevo')),
            campo('notas', 'Notas', lineas: 2),
          ],
        ),
      ],
    );
```

- [ ] **Step 3: `formulario_persona.dart`**

```dart
  void _limpiar() {
    for (final c in _c.values) {
      c.clear();
    }
    setState(() {
      _ubicacion = null;
      _enfermo = _oracion = _entrego = false;
      _estado = 'nuevo';
      _errores = {};
      _vuelta++;
    });
  }
```

`build` (se conserva `campo`, sin `icono`):

```dart
    final zona = s.nombreZona(_zona);
    final r = widget.registro;
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir amigo' : 'Nuevo amigo',
      resumen: _t('nombre').isEmpty ? 'Ficha del amigo' : _t('nombre'),
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar amigo',
      enviando: _enviando,
      vuelta: _vuelta,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        LineaContexto(texto: zona.isEmpty ? 'Elija la zona' : zona, abierta: _zona == null, conError: _errores.containsKey('zona'), hijos: [
          SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona, error: _errores['zona'], alCambiar: (z) => setState(() { _zona = z; _errores.remove('zona'); })),
        ]),
        Seccion('Datos del amigo', [
          campo('nombre', 'Nombre completo'),
          campo('edad', 'Edad (opcional)', numero: true),
          campo('telefono', 'Teléfono (opcional)', teclado: TextInputType.phone, ayuda: 'Ej: 300 123 4567'),
        ]),
        Plegable(
          titulo: 'Dirección y familia',
          resumen: _t('direccion').isEmpty ? 'Opcional' : _t('direccion'),
          abierto: r != null && (r['direccion'] != null || r['familia'] != null || r['lat'] != null),
          hijos: [
            campo('direccion', 'Dirección', ayuda: 'Ej: Calle 17 # 20-15', foco: _focoDireccion),
            BotonDireccion(direccion: _c['direccion']!, buscar: s.repo.ubicarDireccion, hayPunto: _ubicacion != null, foco: _focoDireccion, alUbicar: _ubicar),
            BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, alTocar: _usarGps, opcional: true),
            MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: _ubicar, alto: 200),
            const SizedBox(height: 14),
            campo('familia', 'Familia', lineas: 2),
          ],
        ),
        Plegable(
          titulo: 'Necesidades y oración',
          resumen: _oracion ? 'Pide oración' : _enfermo ? 'Enfermo' : 'Opcional',
          abierto: r != null && (r['calamidad'] != null || r['enfermo'] == true || r['pide_oracion'] == true),
          conError: _errores.containsKey('peticion'),
          hijos: [
            campo('calamidad', 'Necesidad', lineas: 2),
            SiNo('¿Está enfermo?', _enfermo, (v) => setState(() => _enfermo = v)),
            SiNo('¿Pide oración?', _oracion, (v) => setState(() => _oracion = v)),
            if (_oracion) campo('peticion', 'Petición de oración', lineas: 2),
          ],
        ),
        Plegable(
          titulo: 'Seguimiento',
          resumen: _entrego ? 'Se entregó' : estadosSeguimiento[_estado] ?? 'Opcional',
          abierto: r != null && (r['entrego_vida'] == true || r['notas'] != null),
          hijos: [
            SiNo('¿Se entregó a Cristo?', _entrego, (v) => setState(() => _entrego = v)),
            Desplegable('Estado del seguimiento', _estado, estadosSeguimiento, (v) => setState(() => _estado = v ?? 'nuevo')),
            campo('notas', 'Notas', lineas: 2),
          ],
        ),
      ],
    );
```

- [ ] **Step 4: `formulario_reporte.dart`**

```dart
  void _limpiar() {
    for (final e in _c.entries) {
      e.value.text = switch (e.key) {
        'responsable' || 'coordinador' => widget.sesion.perfil.nombre,
        'hogares' || 'personas' || 'aceptan' || 'ninos' => '0',
        _ => '',
      };
    }
    setState(() {
      _manzanas.clear();
      _enfermo = _sordo = _consejeria = _evangelismoNinos = false;
      _receptividad = _dificultad = null;
      _errores = {};
      _vuelta++;
    });
  }
```

`build` (se conservan `campo`, `contador`, `zona` y `codigos`):

```dart
    final nombreZona = s.nombreZona(_zona);
    final casos = [_enfermo, _sordo, _consejeria].where((c) => c).length;
    final r = widget.registro;
    bool falta(List<String> k) => k.any(_errores.containsKey);
    return FormularioUnico(
      titulo: _corrigiendo ? 'Corregir jornada' : 'Nueva jornada',
      resumen: '${_manzanas.length} ${_manzanas.length == 1 ? 'manzana' : 'manzanas'}',
      textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar jornada',
      enviando: _enviando,
      vuelta: _vuelta,
      guardar: _guardar,
      guardarOtro: _corrigiendo ? null : () => _guardar(otro: true),
      hijos: [
        LineaContexto(
          texto: '${textoFecha(_fecha)}, ${nombreZona.isEmpty ? 'elija la zona' : nombreZona}',
          abierta: _zona == null,
          conError: falta(['fecha', 'zona']),
          hijos: [
            SelectorFecha(etiqueta: 'Fecha de la jornada', valor: _fecha, error: _errores['fecha'], alCambiar: (f) => setState(() { _fecha = f; _errores.remove('fecha'); })),
            SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona && !_corrigiendo, error: _errores['zona'],
                alCambiar: (z) => setState(() { _zona = z; _manzanas.clear(); _errores.remove('zona'); })),
          ],
        ),
        Seccion('Manzanas trabajadas', detalle: 'Toque en el mapa las manzanas evangelizadas', [
          PuntoError(
            _errores['manzanas'],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (zona.isEmpty)
                const Text('Primero elija la zona, arriba en «Cambiar».')
              else
                MapaBase(zonas: zona, manzanas: s.manzanas.where((m) => m.zonaId == _zona).toList(), seleccion: _manzanas, alTocar: _tocarMapa, alto: 320),
              if (codigos.isNotEmpty) Aviso('Elegidas: $codigos'),
              if (_errores['manzanas'] != null)
                Padding(padding: const EdgeInsets.only(top: 6), child: Text(_errores['manzanas']!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            ]),
          ),
        ]),
        Seccion('Resultado', [
          contador('hogares', 'Hogares visitados'),
          contador('personas', 'Personas contactadas'),
          contador('aceptan', 'Aceptaron otra visita'),
          const SizedBox(height: 10),
          campo('resultado', 'Resultado espiritual', lineas: 3),
          PuntoError(
            _errores['receptividad'],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Etiqueta('Receptividad del sector (1 baja, 5 alta)'),
              Row(children: [
                for (var n = 1; n <= 5; n++) ...[
                  if (n > 1) const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      selected: _receptividad == '$n',
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: _receptividad == '$n' ? Theme.of(context).colorScheme.primary : null,
                          foregroundColor: _receptividad == '$n' ? Theme.of(context).colorScheme.onPrimary : null,
                        ),
                        onPressed: () => setState(() { _receptividad = '$n'; _errores.remove('receptividad'); }),
                        child: Text('$n', style: const TextStyle(fontSize: 18)),
                      ),
                    ),
                  ),
                ],
              ]),
              if (_errores['receptividad'] != null) Text(_errores['receptividad']!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ]),
          ),
          const SizedBox(height: 14),
          Desplegable('Dificultades encontradas', _dificultad, dificultades, (v) => setState(() { _dificultad = v; _errores.remove('dificultad'); }), error: _errores['dificultad']),
          if (_dificultad == 'otra') campo('dificultad_otra', 'Describa la dificultad'),
        ]),
        Plegable(
          titulo: 'Responsable y coordinador',
          resumen: _t('responsable').isEmpty ? 'Falta' : _t('responsable'),
          abierto: _t('responsable').isEmpty || _t('coordinador').isEmpty,
          conError: falta(['responsable', 'coordinador']),
          hijos: [campo('responsable', 'Nombre del responsable'), campo('coordinador', 'Nombre del coordinador de zona')],
        ),
        Plegable(
          titulo: 'Visitas y dirección',
          resumen: _t('nombres').isEmpty ? 'Opcional' : _t('nombres'),
          abierto: r != null && (r['nombres_visita'] != null || r['direccion'] != null),
          hijos: [campo('nombres', 'Nombres de quienes aceptaron visita', lineas: 2), campo('direccion', 'Dirección o referencia')],
        ),
        Plegable(
          titulo: 'Casos especiales',
          resumen: casos == 0 ? 'Opcional' : '$casos',
          abierto: r != null && casos > 0,
          conError: falta(['caso']),
          hijos: [
            Casilla('Persona enferma que requiere visita', _enfermo, (v) => setState(() => _enfermo = v)),
            Casilla('Persona sorda', _sordo, (v) => setState(() => _sordo = v)),
            Casilla('Consejería o visitación especial', _consejeria, (v) => setState(() => _consejeria = v)),
            if (casos > 0) campo('caso', 'Describa brevemente el caso', lineas: 2),
          ],
        ),
        Plegable(
          titulo: 'Evangelismo a niños',
          resumen: _evangelismoNinos ? '${_t('ninos')} niños' : 'Opcional',
          abierto: r != null && _evangelismoNinos,
          conError: falta(['ninos']),
          hijos: [
            Casilla('Se realizó evangelismo a niños', _evangelismoNinos, (v) => setState(() => _evangelismoNinos = v)),
            if (_evangelismoNinos) contador('ninos', 'Niños alcanzados (aproximado)'),
          ],
        ),
        Plegable(
          titulo: 'Sugerencias',
          resumen: _t('sugerencias').isEmpty ? 'Opcional' : _t('sugerencias'),
          abierto: r != null && r['sugerencias'] != null,
          hijos: [campo('sugerencias', 'Sugerencias', lineas: 2)],
        ),
      ],
    );
```

- [ ] **Step 5: Limpiar**

```bash
git rm movil/lib/ui/pasos.dart
grep -rn "ConSeccion\|FormularioPorPasos\|pasos.dart" movil/lib
```

Borrar `ConSeccion` de `tema.dart` y el parámetro `acento` de `temaIpuc` (`final azul = oscuro ? const Color(0xFFA9C1FF) : Colores.azul;`).
Expected: `grep` sin resultados después de borrar.

- [ ] **Step 6: Comprobar y guardar**

Run: `flutter test; flutter analyze`
Expected: en verde, sin avisos nuevos.

```bash
git add -A movil
git commit -m "feat(app): hogar, amigo y jornada en una sola pantalla" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

## Parte 3: tablas

### Task 11: Tabla común de la web y cultos

**Files:**
- Create: `src/lib/tabla.ts`, `src/lib/tabla.test.ts`, `src/components/ui/TablaDatos.tsx`
- Modify: `src/app/(app)/cultos/page.tsx`, `src/app/globals.css`

**Interfaces:**
- Consumes: `sinTildes` de `@/lib/texto`.
- Produces: `type Valor = string | number | null`; `ordenarFilas<F>(filas: F[], valor: (f: F) => Valor, descendente: boolean): F[]`; `filtrarFilas<F>(filas: F[], consulta: string, texto: (f: F) => string): F[]`; `type Columna<F>`; `<TablaDatos nombre columnas filas inicial? tope? />`; `<Buscador valor alCambiar ayuda />`; `TOPE = 1000`.

- [ ] **Step 1: Prueba que falla, `src/lib/tabla.test.ts`**

```ts
import { describe, expect, it } from "vitest";
import { filtrarFilas, ordenarFilas } from "./tabla";

const filas = [{ n: "Zoila", v: 2 }, { n: "Álvaro", v: null }, { n: "beto", v: 10 }];
const nombres = (f: typeof filas) => f.map((x) => x.n);

describe("tablas", () => {
  it("ordena textos en español y no cambia la lista original", () => {
    expect(nombres(ordenarFilas(filas, (f) => f.n, false))).toEqual(["Álvaro", "beto", "Zoila"]);
    expect(nombres(filas)).toEqual(["Zoila", "Álvaro", "beto"]);
  });
  it("ordena números como números y deja lo vacío al final en los dos sentidos", () => {
    expect(nombres(ordenarFilas(filas, (f) => f.v, false))).toEqual(["Zoila", "beto", "Álvaro"]);
    expect(nombres(ordenarFilas(filas, (f) => f.v, true))).toEqual(["beto", "Zoila", "Álvaro"]);
  });
  it("busca todas las palabras sin fijarse en tildes ni mayúsculas", () => {
    const casas = [{ t: "Calle 18B # 19-30 Rosa Pérez" }, { t: "Carrera 21 Rosa Daza" }];
    expect(filtrarFilas(casas, "rosa perez", (f) => f.t)).toEqual([casas[0]]);
    expect(filtrarFilas(casas, "  ", (f) => f.t)).toEqual(casas);
  });
});
```

- [ ] **Step 2: Ver que falla**

Run: `npx vitest run src/lib/tabla.test.ts`
Expected: FAIL, no existe `./tabla`.

- [ ] **Step 3: `src/lib/tabla.ts`**

```ts
import { sinTildes } from "@/lib/texto";

export type Valor = string | number | null;
/** Lo más que se carga en una lista; al llegar, la tabla avisa. */
export const TOPE = 1000;

export function ordenarFilas<F>(filas: F[], valor: (f: F) => Valor, descendente: boolean): F[] {
  return [...filas].sort((a, b) => {
    const x = valor(a), y = valor(b);
    if (x === null || y === null) return x === y ? 0 : x === null ? 1 : -1;
    const r = typeof x === "number" && typeof y === "number" ? x - y : String(x).localeCompare(String(y), "es", { numeric: true });
    return descendente ? -r : r;
  });
}

export function filtrarFilas<F>(filas: F[], consulta: string, texto: (f: F) => string): F[] {
  const palabras = sinTildes(consulta).split(" ").filter(Boolean);
  if (!palabras.length) return filas;
  return filas.filter((f) => { const t = sinTildes(texto(f)); return palabras.every((p) => t.includes(p)); });
}
```

- [ ] **Step 4: Ver que pasa**

Run: `npx vitest run src/lib/tabla.test.ts`
Expected: PASS (3)

- [ ] **Step 5: `src/components/ui/TablaDatos.tsx`**

```tsx
"use client";
import { useMemo, useState, type ReactNode } from "react";
import { ArrowDown, ArrowUp, ArrowUpDown, Search } from "lucide-react";
import { ordenarFilas, TOPE, type Valor } from "@/lib/tabla";

export type Columna<F> = {
  titulo: string;
  celda: (f: F) => ReactNode;
  /** Sin orden, el encabezado no se puede tocar. */
  orden?: (f: F) => Valor;
  numero?: boolean;
  total?: (filas: F[]) => ReactNode;
};

const PAGINA = 50;

/** Tabla común: ordena al tocar el encabezado, totaliza todas las filas y en el celular cada fila es una tarjeta. */
export default function TablaDatos<F extends { id: string }>({ nombre, columnas, filas, inicial }: {
  nombre: string; columnas: Columna<F>[]; filas: F[];
  /** Orden al entrar: título de la columna. Sin él se respeta el orden en que llegan. */
  inicial?: { titulo: string; descendente: boolean };
}) {
  const [orden, setOrden] = useState(inicial);
  const [cuantas, setCuantas] = useState(PAGINA);
  const ordenadas = useMemo(() => {
    const valor = columnas.find((c) => c.titulo === orden?.titulo)?.orden;
    return valor && orden ? ordenarFilas(filas, valor, orden.descendente) : filas;
  }, [columnas, filas, orden]);
  const hayTotales = columnas.some((c) => c.total);

  return (
    <div className="pila" style={{ gap: 10 }}>
      {filas.length >= TOPE && <p className="aviso" role="status">Se muestran los {TOPE} registros más recientes. Use los filtros para ver los demás.</p>}
      <div className="tabla-envoltura tabla-datos" tabIndex={0} role="region" aria-label={nombre}>
        <table>
          <caption className="solo-lector">{nombre}</caption>
          <thead>
            <tr>
              {columnas.map((c) => {
                const activo = orden?.titulo === c.titulo;
                return (
                  <th key={c.titulo} scope="col" className={c.numero ? "numero" : undefined} aria-sort={activo ? (orden.descendente ? "descending" : "ascending") : undefined}>
                    {c.orden ? (
                      // Los números empiezan de mayor a menor, que es lo que se busca primero.
                      <button type="button" onClick={() => setOrden({ titulo: c.titulo, descendente: activo ? !orden.descendente : !!c.numero })}>
                        {c.titulo}{activo ? (orden.descendente ? <ArrowDown size={14} /> : <ArrowUp size={14} />) : <ArrowUpDown size={14} className="sin-orden" />}
                      </button>
                    ) : c.titulo}
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody>
            {ordenadas.slice(0, cuantas).map((f) => (
              <tr key={f.id}>{columnas.map((c) => <td key={c.titulo} data-titulo={c.titulo} className={c.numero ? "numero" : undefined}><div>{c.celda(f)}</div></td>)}</tr>
            ))}
          </tbody>
          {hayTotales && (
            <tfoot>
              <tr>{columnas.map((c, i) => <td key={c.titulo} data-titulo={i ? c.titulo : undefined} className={c.numero ? "numero" : undefined}>
                {i === 0 ? `Total: ${filas.length}` : c.total ? <div>{c.total(filas)}</div> : null}</td>)}</tr>
            </tfoot>
          )}
        </table>
      </div>
      {ordenadas.length > cuantas && (
        <button type="button" className="boton secundario" style={{ alignSelf: "center" }} onClick={() => setCuantas((n) => n + PAGINA)}>
          Ver más ({ordenadas.length - cuantas} sin mostrar)
        </button>
      )}
    </div>
  );
}

export function Buscador({ valor, alCambiar, ayuda }: { valor: string; alCambiar: (v: string) => void; ayuda: string }) {
  return (
    <label className="buscador">
      <Search size={18} aria-hidden="true" />
      <input type="search" value={valor} onChange={(e) => alCambiar(e.target.value)} placeholder={ayuda} aria-label={ayuda} />
    </label>
  );
}
```

Definir `columnas` con `useMemo` en cada página para que el orden no se recalcule en cada tecla.

- [ ] **Step 6: CSS**

```css
/* Tabla común: encabezado y totales fijos al bajar; en el celular, tarjetas */
.tabla-datos { max-height: min(74vh, 760px); overflow: auto; box-shadow: none; }
.tabla-datos th button { display: inline-flex; align-items: center; gap: 5px; min-height: 28px; border: 0; background: none; color: inherit; font: inherit; cursor: pointer; }
.tabla-datos th[aria-sort] { color: var(--azul); }
.tabla-datos .sin-orden { opacity: 0.4; }
.tabla-datos thead th { z-index: 2; border-bottom: 0; box-shadow: inset 0 -1px var(--linea-fuerte); }
.tabla-datos td small { display: block; color: var(--tenue); }
.tabla-datos tfoot td { position: sticky; bottom: 0; background: var(--suave); font-weight: 700; box-shadow: inset 0 2px var(--linea-fuerte); white-space: nowrap; }
.zona-etiqueta { display: inline-block; padding: 2px 10px; border-radius: 99px; background: var(--suave); color: var(--azul); font-weight: 600; font-size: 0.84rem; white-space: nowrap; }

.buscador { position: relative; flex: 1 1 260px; }
.buscador svg { position: absolute; left: 13px; top: 50%; transform: translateY(-50%); color: var(--tenue); }
.buscador input { width: 100%; min-height: 48px; padding: 0 13px 0 40px; border: 1.5px solid var(--linea-fuerte); border-radius: 12px; background: var(--superficie); color: var(--texto); font: inherit; }

@media (max-width: 700px) {
  .tabla-datos { max-height: none; border: 0; background: none; border-radius: 0; }
  .tabla-datos table, .tabla-datos tbody, .tabla-datos tfoot, .tabla-datos tr { display: block; }
  .tabla-datos thead { display: none; }
  .tabla-datos tr { background: var(--superficie); border: 1px solid var(--linea); border-radius: 14px; padding: 12px 14px; margin-bottom: 10px; }
  .tabla-datos td { display: flex; justify-content: space-between; align-items: baseline; gap: 14px; padding: 4px 0; text-align: right; }
  .tabla-datos td::before { content: attr(data-titulo); color: var(--tenue); font-weight: 500; text-align: left; flex-shrink: 0; }
  .tabla-datos tfoot tr { background: var(--suave); }
  .tabla-datos tfoot td { position: static; box-shadow: none; background: none; }
  .tabla-datos tfoot td:empty { display: none; }
}
```

- [ ] **Step 7: `cultos/page.tsx`**

1. El tipo suma `dueno_casa: string | null; culto_asistentes: { nombre: string }[]`; el `select` pasa a `"id,zona_id,fecha,dia_semana,direccion,dueno_casa,lat,lon,casa,hermanos,amigos,ninos,ofrenda,hubo_enfermos,culto_asistentes(nombre)"` y la consulta termina con `.limit(TOPE)`.
2. Estado y datos derivados, después de `nombreZona`:

```tsx
  const [busqueda, setBusqueda] = useState("");
  const visibles = useMemo(() => filtrarFilas(cultos, busqueda, (c) => [c.direccion, c.dueno_casa, ...c.culto_asistentes.map((a) => a.nombre)].join(" ")), [cultos, busqueda]);
  const columnas = useMemo<Columna<Culto>[]>(() => {
    const suma = (de: (c: Culto) => number) => (f: Culto[]) => f.reduce((a, c) => a + de(c), 0);
    const personas = (c: Culto) => c.hermanos + c.amigos + c.ninos;
    const numero = (titulo: string, de: (c: Culto) => number): Columna<Culto> => ({ titulo, numero: true, celda: de, orden: de, total: suma(de) });
    return [
      { titulo: "Fecha", celda: (c) => <Link href={`/cultos/${c.id}`}>{DIAS[c.dia_semana]} {c.fecha}</Link>, orden: (c) => c.fecha },
      { titulo: "Casa", celda: (c) => <>{c.direccion}{c.dueno_casa && <small>{c.dueno_casa}</small>}</>, orden: (c) => c.direccion },
      { titulo: "Zona", celda: (c) => <span className="zona-etiqueta">{nombreZona(c.zona_id)}</span>, orden: (c) => nombreZona(c.zona_id) },
      numero("Hermanos", (c) => c.hermanos), numero("Amigos", (c) => c.amigos), numero("Niños", (c) => c.ninos), numero("Total", personas),
      { titulo: "Ofrenda", numero: true, celda: (c) => formatoPesos(c.ofrenda), orden: (c) => c.ofrenda, total: (f) => formatoPesos(suma((c) => c.ofrenda)(f)) },
    ];
  }, [nombreZona]);
```

3. `puntos` y los totales `t` de los indicadores salen de `visibles`, no de `cultos`; `Kpi` «Cultos» usa `visibles.length`.
4. La barra de filtros pasa a `className="filtros"` (sin tarjeta), con `<Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por dirección, dueño o asistente" />` primero.
5. La tabla vieja se reemplaza:

```tsx
      {visibles.length === 0
        ? <Vacio icono={<Home size={26} />} titulo={busqueda ? "Ningún culto coincide con la búsqueda" : "No hay cultos en este período"} texto={busqueda ? "Pruebe con menos palabras." : "Cambie el período o registre el primero."} />
        : <TablaDatos nombre="Cultos en casas" columnas={columnas} filas={visibles} inicial={{ titulo: "Fecha", descendente: true }} />}
```

En `globals.css`, `.filtros` queda sin `padding`.

- [ ] **Step 8: Comprobar y guardar**

Run: comprobación web y `npm run build`
Expected: 91 en verde, sin errores nuevos.

```bash
git add -A src
git commit -m "feat(web): tabla común con orden, búsqueda y totales en cultos" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 12: Las demás tablas de la web

**Files:**
- Modify: `src/components/hogares/ListaHogares.tsx`, `src/components/personas/ListaPersonas.tsx`, `src/app/(app)/bis/ninos/page.tsx`, `src/app/(app)/reportes/page.tsx`, `src/app/(app)/casos/page.tsx`, `src/app/(app)/administracion/page.tsx`

**Interfaces:**
- Consumes: `TablaDatos`, `Buscador`, `Columna`, `filtrarFilas`, `TOPE`.

- [ ] **Step 1: Hogares, amigos y niños**

En los tres: la búsqueda deja de ir a la base (quitar el `if (busqueda.trim()) …` y `busqueda` de las dependencias de `cargar`), el límite pasa a `.limit(TOPE)`, el campo «Buscar» se reemplaza por `<Buscador …/>`, la envoltura `tarjeta filtros` pasa a `filtros`, los indicadores y `puntos` salen de `visibles`, y la tabla se reemplaza por `<TablaDatos …/>`.

`ListaHogares.tsx` (ayuda: «Buscar por familia o dirección»):

```tsx
  const visibles = useMemo(() => filtrarFilas(filas, busqueda, (f) => `${f.familia} ${f.direccion}`), [filas, busqueda]);
  const columnas = useMemo<Columna<Fila>[]>(() => [
    { titulo: "Familia", celda: (f) => <Link href={`/bis/${f.id}`} className="quien"><Avatar nombre={f.familia} /><span><b>{f.familia}</b><small>{f.direccion}</small></span></Link>, orden: (f) => f.familia },
    { titulo: "Zona", celda: (f) => <span className="zona-etiqueta">{nombreZona(f.zona_id)}</span>, orden: (f) => nombreZona(f.zona_id) },
    { titulo: "Integrantes", numero: true, celda: (f) => f.personas.length, orden: (f) => f.personas.length, total: (l) => l.reduce((a, f) => a + f.personas.length, 0) },
    { titulo: "Necesidad", celda: (f) => f.calamidad ?? "-", orden: (f) => f.calamidad },
    { titulo: "Seguimiento", celda: (f) => <span className="badge badge-tenue">{ETIQUETA_ESTADO[f.estado_seguimiento]}</span>, orden: (f) => ETIQUETA_ESTADO[f.estado_seguimiento] },
  ], [nombreZona]);
```

`<TablaDatos nombre="Hogares BIS" columnas={columnas} filas={visibles} />`, sin `inicial`: llegan del más reciente al más antiguo.

`ListaPersonas.tsx` (ayuda: «Buscar por nombre o teléfono»):

```tsx
  const visibles = useMemo(() => filtrarFilas(filas, busqueda, (f) => `${f.nombre} ${f.telefono ?? ""}`), [filas, busqueda]);
  const columnas = useMemo<Columna<Fila>[]>(() => [
    { titulo: "Nombre", celda: (f) => <Link href={`/amigos/${f.id}`} className="quien"><Avatar nombre={f.nombre} /><span><b>{f.nombre}</b><small>{f.telefono ?? "Sin teléfono"}</small></span></Link>, orden: (f) => f.nombre },
    { titulo: "Edad", numero: true, celda: (f) => f.edad ?? "-", orden: (f) => f.edad },
    { titulo: "Zona", celda: (f) => <span className="zona-etiqueta">{nombreZona(f.zona_id)}</span>, orden: (f) => nombreZona(f.zona_id) },
    { titulo: "Situación", celda: (f) => <Etiquetas fila={f} /> },
    { titulo: "Seguimiento", celda: (f) => <span className="badge badge-tenue">{ETIQUETA_ESTADO[f.estado_seguimiento]}</span>, orden: (f) => ETIQUETA_ESTADO[f.estado_seguimiento] },
  ], [nombreZona]);
```

`bis/ninos/page.tsx` (ayuda: «Buscar por nombre, familia o colegio»):

```tsx
  const visibles = useMemo(() => filtrarFilas(ninos, busqueda, (n) => `${n.nombre} ${n.hogares?.familia ?? ""} ${n.colegio ?? ""}`), [ninos, busqueda]);
  const columnas = useMemo<Columna<Nino>[]>(() => [
    { titulo: "Niño", celda: (n) => <Link href={`/bis/ninos/${n.id}`} className="quien"><Avatar nombre={n.nombre} /><span><b>{n.nombre}</b><small>{[n.parentesco, nombreZona(n.zona_id)].filter(Boolean).join(", ")}</small></span></Link>, orden: (n) => n.nombre },
    { titulo: "Edad", numero: true, celda: (n) => n.edad, orden: (n) => n.edad },
    { titulo: "Hogar", celda: (n) => (n.hogares ? <Link href={`/bis/${n.hogares.id}`}>{n.hogares.familia}</Link> : "-"), orden: (n) => n.hogares?.familia ?? null },
    { titulo: "Colegio", celda: (n) => (n.colegio ? <>{n.colegio}{n.grado && <small>{n.grado}</small>}</> : "-"), orden: (n) => n.colegio },
    { titulo: "Situación", celda: (n) => <Etiquetas fila={n} /> },
    { titulo: "Seguimiento", celda: (n) => <span className="badge badge-tenue">{ETIQUETA_ESTADO[n.estado_seguimiento]}</span>, orden: (n) => ETIQUETA_ESTADO[n.estado_seguimiento] },
  ], [nombreZona]);
```

con `inicial={{ titulo: "Niño", descendente: false }}`.

- [ ] **Step 2: `reportes/page.tsx` completo**

```tsx
"use client";
import Link from "next/link";
import { Suspense, useEffect, useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import { AlertTriangle, ClipboardList, PlusCircle } from "lucide-react";
import { Vacio } from "@/components/ui/Datos";
import TablaDatos, { Buscador, type Columna } from "@/components/ui/TablaDatos";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import type { Zona } from "@/lib/tipos";

type Fila = {
  id: string; fecha_jornada: string; responsable_nombre: string; hogares_visitados: number | null; personas_contactadas: number | null;
  manzanas_pendientes: boolean; zonas: { nombre: string } | null;
};

const suma = (de: (f: Fila) => number | null) => (filas: Fila[]) => filas.reduce((a, f) => a + (de(f) ?? 0), 0);
const COLUMNAS: Columna<Fila>[] = [
  { titulo: "Fecha", celda: (f) => <Link href={`/reportes/${f.id}`}>{f.fecha_jornada}</Link>, orden: (f) => f.fecha_jornada },
  { titulo: "Zona", celda: (f) => <span className="zona-etiqueta">{f.zonas?.nombre ?? "Sin zona"}</span>, orden: (f) => f.zonas?.nombre ?? null },
  { titulo: "Responsable", celda: (f) => f.responsable_nombre, orden: (f) => f.responsable_nombre },
  { titulo: "Hogares", numero: true, celda: (f) => f.hogares_visitados ?? "-", orden: (f) => f.hogares_visitados, total: suma((f) => f.hogares_visitados) },
  { titulo: "Personas", numero: true, celda: (f) => f.personas_contactadas ?? "-", orden: (f) => f.personas_contactadas, total: suma((f) => f.personas_contactadas) },
  { titulo: "Mapa", celda: (f) => <span className={`badge ${f.manzanas_pendientes ? "badge-aviso" : "badge-exito"}`}>{f.manzanas_pendientes ? "Falta marcar manzanas" : "Completo"}</span>, orden: (f) => (f.manzanas_pendientes ? 0 : 1) },
];

export default function PaginaReportes() {
  return <Suspense fallback={<p className="tenue">Cargando reportes...</p>}><ListaReportes /></Suspense>;
}

function ListaReportes() {
  const parametros = useSearchParams();
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [zona, setZona] = useState("");
  const [desde, setDesde] = useState("");
  const [hasta, setHasta] = useState("");
  const [pendientes, setPendientes] = useState(parametros.get("pendientes") === "1");
  const [busqueda, setBusqueda] = useState("");
  const [filas, setFilas] = useState<Fila[] | null>(null);
  const [error, setError] = useState(false);

  useEffect(() => {
    void crearClienteNavegador().from("zonas").select("*").order("numero").then(({ data }) => setZonas((data ?? []) as Zona[]));
  }, []);

  useEffect(() => {
    let vigente = true;
    let c = crearClienteNavegador().from("reportes")
      .select("id,fecha_jornada,responsable_nombre,hogares_visitados,personas_contactadas,manzanas_pendientes,zonas(nombre)")
      .order("fecha_jornada", { ascending: false }).limit(TOPE);
    if (zona) c = c.eq("zona_id", zona);
    if (desde) c = c.gte("fecha_jornada", desde);
    if (hasta) c = c.lte("fecha_jornada", hasta);
    if (pendientes) c = c.eq("manzanas_pendientes", true);
    void c.then(({ data, error: fallo }) => {
      if (!vigente) return;
      setError(!!fallo);
      setFilas((data ?? []) as unknown as Fila[]);
    });
    return () => { vigente = false; };
  }, [zona, desde, hasta, pendientes]);

  const visibles = useMemo(() => filtrarFilas(filas ?? [], busqueda, (f) => `${f.responsable_nombre} ${f.zonas?.nombre ?? ""}`), [filas, busqueda]);
  const conFiltros = !!(zona || desde || hasta || pendientes || busqueda);
  const limpiar = () => { setZona(""); setDesde(""); setHasta(""); setPendientes(false); setBusqueda(""); };

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1>Reportes de evangelismo</h1>
          <p className="tenue">Las jornadas registradas en cada zona</p>
        </div>
        <Link href="/nuevo-reporte" className="boton"><PlusCircle size={18} /><span>Registrar jornada</span></Link>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por responsable" />
        <label className="campo"><span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <label className="campo"><span>Desde</span><input type="date" value={desde} onChange={(e) => setDesde(e.target.value)} /></label>
        <label className="campo"><span>Hasta</span><input type="date" value={hasta} onChange={(e) => setHasta(e.target.value)} /></label>
        <label className={`casilla ${pendientes ? "casilla-activa" : ""}`}>
          <input type="checkbox" checked={pendientes} onChange={(e) => setPendientes(e.target.checked)} /><span>Solo por marcar en el mapa</span>
        </label>
        {conFiltros && <button type="button" className="boton fantasma" onClick={limpiar}>Quitar filtros</button>}
      </div>

      {error && <p className="aviso" role="alert"><AlertTriangle size={18} /><span>No se pudieron cargar los reportes. Recargue la página.</span></p>}
      {filas === null ? <p className="tenue">Cargando reportes...</p>
        : visibles.length > 0 ? <TablaDatos nombre="Reportes de evangelismo" columnas={COLUMNAS} filas={visibles} inicial={{ titulo: "Fecha", descendente: true }} />
        : !error && <Vacio icono={<ClipboardList size={26} />} titulo={conFiltros ? "Ningún reporte coincide con los filtros" : "Todavía no hay reportes"} texto={conFiltros ? "Quite algún filtro." : "Registre la primera jornada con el botón de arriba."} />}
    </div>
  );
}
```

- [ ] **Step 3: `casos/page.tsx`**

Conservar estados, `cargar` y `cambiar`; el límite pasa a `.limit(TOPE)`; borrar `obtenerIconoTipo` y `cargando`. En el `useEffect` que llama a `cargar`, agregar el mismo comentario `eslint-disable-next-line` de las otras listas. Agregar búsqueda y columnas:

```tsx
  const [busqueda, setBusqueda] = useState("");
  const visibles = filtrarFilas(casos, busqueda, (c) => `${c.descripcion} ${ETIQUETA_CASO[c.tipo]} ${c.zonas?.nombre ?? ""}`);
  const columnas: Columna<Caso>[] = [
    { titulo: "Jornada", celda: (c) => <Link href={`/reportes/${c.reporte_id}`}>{c.reportes?.fecha_jornada ?? "Ver"}</Link>, orden: (c) => c.reportes?.fecha_jornada ?? null },
    { titulo: "Tipo", celda: (c) => ETIQUETA_CASO[c.tipo] ?? c.tipo, orden: (c) => ETIQUETA_CASO[c.tipo] },
    { titulo: "Zona", celda: (c) => <span className="zona-etiqueta">{c.zonas?.nombre ?? "Sin zona"}</span>, orden: (c) => c.zonas?.nombre ?? null },
    { titulo: "Descripción", celda: (c) => c.descripcion || "-" },
    { titulo: "Estado", celda: (c) => <span className={`badge ${c.estado === "pendiente" ? "badge-aviso" : "badge-exito"}`}>{c.estado === "pendiente" ? "Pendiente" : "Atendido"}</span>, orden: (c) => c.estado },
    { titulo: "Acción", celda: (c) => <button type="button" className="boton secundario" onClick={() => void cambiar(c)}>{c.estado === "pendiente" ? "Marcar atendido" : "Reabrir"}</button> },
  ];
```

`return`: encabezado `<h1>Casos especiales</h1>` con «Personas enfermas, sordas o con necesidad de visitación detectadas en las jornadas»; `<div className="filtros">` con `<Buscador … ayuda="Buscar en los casos" />` y los tres selectores actuales como `<label className="campo">`; el aviso de error; y:

```tsx
      {visibles.length > 0
        ? <TablaDatos nombre="Casos especiales" columnas={columnas} filas={visibles} inicial={{ titulo: "Jornada", descendente: true }} />
        : !error && <Vacio icono={<HeartPulse size={26} />} titulo={estado === "pendiente" ? "No hay casos pendientes" : "No hay casos con estos filtros"} />}
```

- [ ] **Step 4: Usuarios en `administracion/page.tsx`**

La tabla de `:248` se reemplaza por `<TablaDatos nombre="Usuarios" columnas={columnasUsuarios} filas={perfiles} inicial={{ titulo: "Usuario", descendente: false }} />`, sin `useMemo` (la página tiene un `return` anticipado y el hook no puede ir después):

```tsx
  const alcance = (p: Perfil) => (p.sector_id ? `Sector ${sectores.find((s) => s.id === p.sector_id)?.numero ?? ""}` : nombreZona(p.zona_id));
  const columnasUsuarios: Columna<Perfil>[] = [
    { titulo: "Usuario", celda: (p) => <span className="quien"><Avatar nombre={p.nombre_completo} /><span><b>{p.nombre_completo}</b>{p.id === perfil.id && <small>Su cuenta actual</small>}</span></span>, orden: (p) => p.nombre_completo },
    { titulo: "Rol", celda: (p) => ETIQUETA_ROL[p.rol], orden: (p) => ETIQUETA_ROL[p.rol] },
    { titulo: "Zona", celda: (p) => <span className="zona-etiqueta">{alcance(p)}</span>, orden: alcance },
    { titulo: "Estado", celda: (p) => <span className={`badge ${p.activo ? "badge-exito" : "badge-aviso"}`}>{p.activo ? "Activo" : "Inactivo"}</span>, orden: (p) => (p.activo ? 0 : 1) },
    { titulo: "Acción", celda: (p) => (p.id === perfil.id ? "-" : <button type="button" className={`boton ${p.activo ? "peligro" : "secundario"}`} onClick={() => void alternarActivo(p)}>{p.activo ? "Desactivar" : "Activar"}</button>) },
  ];
```

Declararlas después de `nombreZona` y `alternarActivo`, y quitar los íconos de lucide que queden sin uso.

- [ ] **Step 5: Comprobar y guardar**

Run: comprobación web; `npm run build`; `grep -rn "Total casos\|Paginación" src`
Expected: 91 en verde; ESLint con 3 errores conocidos o menos; `grep` sin resultados.

```bash
git add -A src
git commit -m "feat(web): la tabla común en hogares, amigos, niños, reportes, casos y usuarios" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 13: Tablas de la app

**Files:**
- Modify: `movil/lib/ui/tabla.dart`, `movil/lib/pantallas/registros.dart`
- Test: `movil/test/tabla_test.dart` (existente)

**Interfaces:**
- Produces: `TablaRegistros` sin el parámetro `color`.

- [ ] **Step 1: Prueba de celular angosto con letra grande, en `tabla_test.dart`**

```dart
  testWidgets('cabe en un celular angosto con letra grande', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: temaIpuc(),
      builder: (c, h) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: h!),
      home: Scaffold(
        body: TablaRegistros(columnas: columnas, filas: filas, totales: const [('2', 'amigos')], vacio: '', alTocar: (_) {}, alRecargar: () async {}),
      ),
    ));
    expect(t.takeException(), isNull);
    // El encabezado se puede tocar con el dedo.
    expect(t.getSize(find.ancestor(of: find.text('Nombre'), matching: find.byType(InkWell)).first).height, greaterThanOrEqualTo(44));
  });
```

Importar `package:evangelismo_ipuc/ui/tema.dart`.

- [ ] **Step 2: Ver que falla**

Run: `flutter test test/tabla_test.dart`
Expected: FAIL por la altura del encabezado (hoy cerca de 40).

- [ ] **Step 3: Estilo en `tabla.dart`**

Quitar `color` del constructor y del campo. En `build`, `final esquema = Theme.of(context).colorScheme;` y:

- Encabezado: `Material(color: esquema.surface, …)`; el `InkWell` lleva `child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Row(…))` en vez del `Padding` vertical; el texto `TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: i == _columna ? esquema.primary : Colores.tenue)`; la flecha con `color: esquema.primary`.
- Total: `decoration: BoxDecoration(color: esquema.secondaryContainer, border: Border(top: BorderSide(color: esquema.outlineVariant), bottom: BorderSide(color: esquema.outlineVariant)))` en vez de `color`; quitar `letterSpacing`.
- Filas: envolver la lista en `ColoredBox(color: esquema.surface, …)`; el lápiz con `color: esquema.primary`.

En `registros.dart`, quitar `color: color` y la variable `color`.

- [ ] **Step 4: Comprobar y guardar**

Run: `flutter test; flutter analyze`
Expected: en verde, sin avisos nuevos.

```bash
git add movil
git commit -m "feat(app): tablas de registros con el estilo nuevo" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 14: Cierre

**Files:**
- Modify: `movil/pubspec.yaml` (versión `1.2.0+5`)

- [ ] **Step 1: Revisión visual de la web**

Con `npm run dev`, capturar `/ingreso` en 1280×800 y 390×844, en claro y en oscuro (`--force-dark-mode`), y abrir las imágenes. Las pantallas internas piden cuenta: preparar para el usuario esta lista y pedirle que las recorra en `http://localhost:3000` con la suya, sin guardar registros de prueba, porque ese sitio usa la base real:

1. Menú: sección activa en dorado, en computador y celular.
2. Nuevo culto: tocar una casa reciente, sumar, guardar sin dirección y ver que baja al campo.
3. Corregir un culto con nombres: los conteos no cambian.
4. Cultos: ordenar por ofrenda, buscar sin tildes, ver totales; en celular, tarjetas.

- [ ] **Step 2: Todas las comprobaciones juntas**

Run: `npx vitest run; npx tsc --noEmit; npx eslint src; npm run build` y, en `movil/`, `flutter test; flutter analyze`
Expected: vitest 91 en verde, `tsc` limpio, ESLint sin errores nuevos, build correcto, pruebas de la app en verde.

- [ ] **Step 3: Versión**

`version: 1.2.0+5` en `movil/pubspec.yaml`.

```bash
git add movil/pubspec.yaml
git commit -m "chore(app): versión 1.2.0 con la interfaz nueva" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

- [ ] **Step 4: Pedir permiso para publicar**

Parar aquí. Publicar la web (merge y push a `main`), correr las pruebas contra producción y repartir la APK necesitan el sí del usuario. Usar superpowers:finishing-a-development-branch.
