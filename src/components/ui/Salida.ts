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

type Navegador = Window & { navigation?: { currentEntry?: { index: number } } };

const posicion = () => (window as Navegador).navigation?.currentEntry?.index;

let sucio: (() => boolean) | null = null;
/** Dirección e índice de la guarda mientras se está en ella. */
let guarda: { url: string; indice?: number } | null = null;
/** Movimiento del historial que pedimos y que el router no debe ver. */
let viaje: { destino?: number; fin: Promise<void>; llegar: () => void } | null = null;
/** Dónde estaba el cursor antes del último toque del ratón o del dedo. */
let antes: HTMLElement | null = null;
/** El último toque fue el botón Atrás del ratón: le quita el cursor al campo. */
let conRaton = false;

/**
 * La entrada actual es la guarda: por su marca o, si el router se la borró al reemplazar la entrada, por su sitio.
 * La dirección sola no sirve: la entrada del formulario tiene la misma.
 */
const enGuarda = () => !!window.history.state?.__salida
  || (guarda?.indice !== undefined && guarda.indice === posicion() && guarda.url === window.location.href);

const marcarGuarda = () => { guarda = { url: window.location.href, indice: posicion() }; };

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

/** Se mueve por el historial a escondidas del router. */
function viajar(pasos: number) {
  const aqui = posicion();
  let llegar = () => {};
  const fin = new Promise<void>((listo) => { llegar = listo; });
  viaje = { destino: aqui === undefined ? undefined : aqui + pasos, fin, llegar };
  window.history.go(pasos);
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
  let salio = false;
  const marcar = () => { salio = true; };
  window.addEventListener("popstate", marcar, { once: true });
  window.addEventListener("beforeunload", marcar, { once: true });
  window.history.back();
  setTimeout(() => {
    window.removeEventListener("popstate", marcar);
    window.removeEventListener("beforeunload", marcar);
    if (!salio) window.location.replace("/mapa");
  }, 600);
}

function alMoverse(e: PopStateEvent) {
  if (viaje) {
    e.stopImmediatePropagation();
    const aqui = posicion();
    // Con la pregunta abierta, otro Atrás la cierra con «no» y sigue su camino: se vuelve a pedir el nuestro.
    if (viaje.destino !== undefined && aqui !== undefined && aqui !== viaje.destino) {
      window.history.go(viaje.destino - aqui);
      return;
    }
    const { llegar } = viaje;
    viaje = null;
    llegar();
    return;
  }
  if (!guarda) return;
  const actual = posicion();
  const salto = guarda.indice !== undefined && actual !== undefined ? guarda.indice - actual : 1;
  // La entrada justo debajo de la guarda es la del propio formulario.
  const enElFormulario = salto === 1 && window.location.href === guarda.url;
  if (!sucio?.()) {
    guarda = null;
    soltarDesplazamiento();
    // Se cambió y se deshizo: este Atrás solo quitó la guarda, falta el de verdad.
    if (enElFormulario) { e.stopImmediatePropagation(); window.history.back(); }
    return;
  }
  if (!preguntar()) {
    e.stopImmediatePropagation();
    if (conRaton) devolverCursor();
    void viajar(salto);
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
  if (!saleDeAqui(a.href, window.location.href)) return;
  if (!preguntar()) {
    e.preventDefault();
    e.stopPropagation();
    devolverCursor();
    return;
  }
  if (!enGuarda()) return;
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
    if (cambios) ponerGuarda();
  }, [cambios]);

  return {
    reiniciar: setBase,
    terminar(seguir: () => void) {
      // La respuesta solo mueve a la persona si sigue en este formulario, o si lo cerró y no abrió otro («Cancelar»:
      // la ficha se recarga). No la mueve si se fue, si ya aceptó salir ni si abrió el formulario de nuevo.
      if (window.location.pathname !== ruta.current || sucio !== propio.current) return;
      sucio = null;
      void quitarGuarda().then(seguir);
    },
  };
}
