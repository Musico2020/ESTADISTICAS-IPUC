"use client";
import { useEffect, useRef, useState } from "react";
import { hayCambios, saleDeAqui } from "@/lib/salida";

/*
 * «¿Salir sin guardar?» en los formularios. Hay un solo formulario a la vez.
 *  - Enlaces de la app: un clic capturado en window, antes de que Link lo vea.
 *  - «Cancelar» y cerrar sesión: salir().
 *  - Cerrar o recargar la pestaña: la pregunta del navegador (beforeunload).
 *  - Atrás: con el primer cambio se agrega al historial una entrada repetida (la «guarda»). Atrás cae en la del
 *    formulario, en la misma dirección, y ahí se pregunta. Antes de ir a otra parte la guarda se quita.
 */

type Entrada = { index: number; key: string; sameDocument: boolean };
type Navegador = Window & { navigation?: { currentEntry?: Entrada; entries(): Entrada[] } };

const nav = () => (window as Navegador).navigation;
/** La clave de la entrada actual. El índice no sirve para recordarla: baja cuando el navegador bota las más viejas. */
const clave = () => nav()?.currentEntry?.key;
/** La clave de la entrada que está a tantos pasos de aquí. */
const claveA = (pasos: number) => { const i = nav()?.currentEntry?.index; return i === undefined ? undefined : nav()!.entries()[i + pasos]?.key; };
/** Un Atrás más desde aquí no saldría del documento. */
const atrasSigueAqui = () => { const i = nav()?.currentEntry?.index; return i !== undefined && !!nav()!.entries()[i - 1]?.sameDocument; };
/** Cuántos pasos hay de aquí a la entrada de esa clave; undefined si no se puede saber. */
function pasosA(destino?: string) {
  const i = destino === undefined ? -1 : nav()!.entries().findIndex((e) => e.key === destino);
  return i < 0 ? undefined : i - nav()!.currentEntry!.index;
}

let sucio: (() => boolean) | null = null;
/** Dirección y clave de la guarda mientras se está en ella. */
let guarda: { url: string; clave?: string } | null = null;
/** Movimiento del historial que pedimos y que el router no debe ver. */
let viaje: { destino?: string; pasos: number; pedido: boolean; fin: Promise<void>; llegar: () => void } | null = null;
/** El Atrás ya consentido, mientras el navegador no lo cumple. */
let saliendo: Promise<void> | null = null;
/** Dónde estaba el cursor antes del último toque del ratón o del dedo. */
let antes: HTMLElement | null = null;
/** El último toque fue el botón Atrás del ratón: le quita el cursor al campo. */
let conRaton = false;

/**
 * La entrada actual es la guarda: por su marca o, si el router se la borró al reemplazar la entrada, por su sitio.
 * La dirección sola no sirve: la entrada del formulario tiene la misma.
 */
const enGuarda = () => !!window.history.state?.__salida
  || (guarda?.clave !== undefined && guarda.clave === clave() && guarda.url === window.location.href);

const marcarGuarda = () => { guarda = { url: window.location.href, clave: clave() }; };

function preguntar() {
  if (!sucio?.()) return true;
  if (!window.confirm("¿Salir sin guardar? Se perderá lo que escribió.")) return false;
  // Aceptado: este formulario ya no pregunta más, aunque la salida tarde y la persona toque la página.
  sucio = null;
  return true;
}

/** Vuelve el cursor adonde estaba antes del toque que pidió salir. */
function devolverCursor() {
  if (antes?.isConnected && antes.closest(".formulario")) antes.focus({ preventScroll: true });
}

function ponerGuarda() {
  // Si ya se está en una (se llegó con Adelante), se sigue con esa.
  if (!enGuarda()) {
    // Al volver de la guarda el navegador no debe mover la página.
    window.history.scrollRestoration = "manual";
    window.history.pushState({ ...window.history.state, __salida: true }, "", window.location.href);
  }
  marcarGuarda();
}

const soltarDesplazamiento = () => setTimeout(() => { window.history.scrollRestoration = "auto"; }, 100);

/**
 * Pide lo que falte del viaje. El navegador puede botar un movimiento sin avisar: se pide otra vez y, si tampoco
 * llega, se sigue desde donde se esté.
 */
function pedir(este: NonNullable<typeof viaje>, intentos: number) {
  if (viaje !== este) return;
  const faltan = pasosA(este.destino) ?? este.pasos;
  // go(0) recargaría la página.
  if (!faltan || !intentos) { este.llegar(); return; }
  este.pedido = true;
  window.history.go(faltan);
  // Con margen: pedido otra vez mientras va en camino, se pasaría de largo.
  setTimeout(() => pedir(este, intentos - 1), 1500);
}

/** Se mueve por el historial a escondidas del router, ya o dentro de [demora] milisegundos. */
function viajar(pasos: number, demora = 0) {
  let listo = () => {};
  const fin = new Promise<void>((ok) => { listo = ok; });
  const este = { destino: claveA(pasos), pasos, pedido: false, fin, llegar: () => { viaje = null; listo(); } };
  viaje = este;
  if (demora) setTimeout(() => pedir(este, 2), demora);
  else pedir(este, 2);
  return fin;
}

/** Quita la guarda, si se está en ella, antes de ir a otra parte: así no queda el formulario repetido en el historial. */
function quitarGuarda(): Promise<void> {
  // Hay un movimiento en camino: hasta que llegue no se sabe en qué entrada se está.
  if (viaje) return viaje.fin.then(quitarGuarda);
  if (!enGuarda()) return Promise.resolve();
  guarda = null;
  return viajar(-1).then(() => { soltarDesplazamiento(); });
}

/** Atrás de verdad, ya consentido. Si no hay a dónde volver (se abrió directo en el formulario) va al inicio. */
function irAtras() {
  saliendo = new Promise((listo) => {
    let salio = false;
    const fin = () => { saliendo = null; listo(); };
    const movido = () => { salio = true; fin(); };
    const descargando = () => { salio = true; };
    window.addEventListener("popstate", movido, { once: true });
    window.addEventListener("beforeunload", descargando, { once: true });
    window.history.back();
    setTimeout(() => {
      window.removeEventListener("popstate", movido);
      window.removeEventListener("beforeunload", descargando);
      if (!salio) window.location.replace("/mapa");
      fin();
    }, 600);
  });
}

function alMoverse(e: PopStateEvent) {
  if (viaje) {
    e.stopImmediatePropagation();
    // Otro Atrás llegó antes de pedir el regreso: se pide desde donde haya quedado.
    if (!viaje.pedido) return;
    const faltan = pasosA(viaje.destino);
    if (faltan) window.history.go(faltan);
    else viaje.llegar();
    return;
  }
  if (!guarda) return;
  const salto = pasosA(guarda.clave) ?? 1;
  // La entrada justo debajo de la guarda es la del propio formulario.
  const enElFormulario = salto === 1 && window.location.href === guarda.url;
  if (!sucio?.()) {
    guarda = null;
    soltarDesplazamiento();
    // Se cambió y se deshizo: este Atrás solo quitó la guarda, falta el de verdad.
    if (enElFormulario) { e.stopImmediatePropagation(); window.history.back(); }
    return;
  }
  const altura = window.scrollY;
  if (!preguntar()) {
    e.stopImmediatePropagation();
    if (conRaton) devolverCursor();
    // Con la pregunta abierta, otro Atrás la cierra con «no» y sigue su camino. El regreso se pide un instante después,
    // cuando ese ya llegó: pedido antes, el navegador lo toma como «Detener» y corta el guardado que esté en camino.
    // Salvo que ese otro Atrás salga del documento (se abrió desde un marcador): ahí solo «Detener» lo frena.
    // Ese otro Atrás pudo mover la página a la altura de la lista.
    void viajar(salto, atrasSigueAqui() ? 50 : 0).then(() => { if (window.scrollY !== altura) window.scrollTo(0, altura); });
    return;
  }
  guarda = null;
  soltarDesplazamiento();
  if (enElFormulario) { e.stopImmediatePropagation(); irAtras(); }
}

function alTocar(e: MouseEvent) {
  if (e.defaultPrevented || e.button !== 0 || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
  const a = (e.target as Element).closest?.("a[href]");
  if (!(a instanceof HTMLAnchorElement) || a.hasAttribute("download") || (a.target && a.target !== "_self")) return;
  // Con el regreso en camino la dirección puede no ser la del formulario: se pregunta vaya adonde vaya.
  if (!viaje && !saleDeAqui(a.href, window.location.href)) return;
  if (!preguntar()) {
    e.preventDefault();
    e.stopPropagation();
    devolverCursor();
    return;
  }
  if (!enGuarda() && !viaje) return;
  e.preventDefault();
  e.stopPropagation();
  // Primero se quita la guarda y después se repite el clic, para que Link navegue como siempre.
  void quitarGuarda().then(() => a.click());
}

function escuchar() {
  window.addEventListener("click", alTocar, true);
  window.addEventListener("popstate", alMoverse, true);
  window.addEventListener("beforeunload", (e) => {
    if (!sucio?.()) return;
    e.preventDefault();
    e.returnValue = "";
  });
  // Con el teclado el cursor está donde la persona lo dejó: no hay que devolverlo a ninguna parte.
  window.addEventListener("keydown", () => { antes = null; conRaton = false; }, true);
  window.addEventListener("mousedown", (e) => {
    antes = document.activeElement as HTMLElement | null;
    conRaton = e.button === 3;
  }, true);
}

// Al cargar el módulo y no al montar un formulario: los oyentes de popstate corren en el orden en que se agregaron,
// y el nuestro tiene que ir antes que el del router para poder frenarlo. Eso solo se cumple porque Navegacion.tsx,
// que está en el layout, importa este módulo: si deja de hacerlo, se cargaría con el primer formulario, ya tarde.
if (typeof window !== "undefined") {
  escuchar();
  // Se recargó la pestaña estando en la guarda: se sigue contando con ella, haya o no formulario.
  if (window.history.state?.__salida) marcarGuarda();
}

/** Para «Cancelar» y cerrar sesión: pregunta si hace falta y, si se sale, sigue. */
export function salir(seguir: () => void) {
  if (!preguntar()) { devolverCursor(); return; }
  void quitarGuarda().then(seguir);
}

/**
 * Lo usa cada formulario. [datos] se compara con los del principio; reiniciar() fija los del formulario vacío de
 * «registrar otro» y terminar() sigue después de guardar, sin preguntar y sin dejar la guarda en el historial.
 */
export function useSalida<T>(datos: T) {
  const [base, setBase] = useState(datos);
  const cambios = hayCambios(base, datos);
  const actual = useRef(cambios);
  const propio = useRef<() => boolean>(null);
  const ruta = useRef("");
  const huella = JSON.stringify(datos);

  useEffect(() => {
    ruta.current = window.location.pathname;
    const este = () => actual.current;
    propio.current = este;
    sucio = este;
    return () => {
      propio.current = null;
      if (sucio === este) sucio = null;
    };
  }, []);

  useEffect(() => {
    actual.current = cambios;
    // Con cada cambio, no solo el primero: si se aceptó salir y el formulario sigue ahí, se vuelve a proteger.
    if (!cambios) return;
    sucio = propio.current;
    // Con un movimiento en camino no se toca el historial: pushState lo cancelaría.
    if (!viaje && !saliendo) ponerGuarda();
  }, [cambios, huella]);

  return {
    reiniciar: setBase,
    terminar: function terminar(seguir: () => void) {
      // Con un movimiento del historial a medias la dirección no dice dónde está la persona: se espera.
      const enCamino = viaje?.fin ?? saliendo;
      if (enCamino) { void enCamino.then(() => terminar(seguir)); return; }
      // La respuesta mueve a la persona si el formulario sigue en pantalla, con cambios y sin haber aceptado salir (sin la
      // Navigation API la dirección puede ser todavía la de la lista); o si sigue en su dirección y está a la vista, o lo
      // cerró («Cancelar»: la ficha se recarga) y no hay otro con cambios. Así nada guardado queda con su formulario.
      const protegido = !!sucio?.() && sucio === propio.current;
      if (!protegido && (window.location.pathname !== ruta.current || (!propio.current && sucio?.()))) return;
      sucio = null;
      // El formulario queda quieto hasta que la página cambie. Si el cambio se pierde (un enlace a la misma página lo
      // descarta), se pide otra vez; una corrección se cierra en el acto y no se repite.
      void quitarGuarda().then(() => { seguir(); setTimeout(() => { if (propio.current) seguir(); }, 8000); });
    },
  };
}
