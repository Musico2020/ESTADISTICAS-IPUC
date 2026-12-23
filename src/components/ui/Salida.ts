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
/** La persona ya aceptó salir: no se le vuelve a preguntar hasta que siga usando la página. */
let consentido = false;
/** El próximo movimiento del historial es nuestro y el router no lo debe ver. */
let alLlegar: (() => void) | null = null;
let repitiendo = false;
let antes: HTMLElement | null = null;
/** El último toque fue el botón Atrás del ratón: le quita el cursor al campo. */
let conRaton = false;

const enGuarda = () => guarda?.url === window.location.href;

function preguntar() {
  if (consentido || !sucio?.()) return true;
  consentido = window.confirm("¿Salir sin guardar? Se perderá lo que escribió.");
  return consentido;
}

/** Vuelve el cursor adonde estaba antes del toque que pidió salir. */
function devolverCursor() {
  if (antes?.isConnected && antes.closest(".formulario")) antes.focus({ preventScroll: true });
}

function ponerGuarda() {
  if (enGuarda()) return;
  // Al volver de la guarda el navegador no debe mover la página.
  window.history.scrollRestoration = "manual";
  window.history.pushState({ ...window.history.state, __salida: true }, "", window.location.href);
  guarda = { url: window.location.href, indice: posicion() };
}

const soltarDesplazamiento = () => setTimeout(() => { window.history.scrollRestoration = "auto"; }, 100);

/** Quita la guarda, si se está en ella, antes de ir a otra parte: así no queda el formulario repetido en el historial. */
function quitarGuarda() {
  if (!enGuarda()) return Promise.resolve();
  guarda = null;
  return new Promise<void>((listo) => {
    alLlegar = () => { soltarDesplazamiento(); listo(); };
    window.history.back();
  });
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
  if (alLlegar) {
    e.stopImmediatePropagation();
    const seguir = alLlegar;
    alLlegar = null;
    seguir();
    return;
  }
  if (!guarda) return;
  const enElFormulario = window.location.href === guarda.url;
  if (!sucio?.()) {
    guarda = null;
    soltarDesplazamiento();
    // Se cambió y se deshizo: este Atrás solo quitó la guarda, falta el de verdad.
    if (enElFormulario) { e.stopImmediatePropagation(); window.history.back(); }
    return;
  }
  const actual = posicion();
  const salto = guarda.indice !== undefined && actual !== undefined ? guarda.indice - actual : 1;
  if (!preguntar()) {
    e.stopImmediatePropagation();
    if (conRaton) devolverCursor();
    alLlegar = () => {};
    window.history.go(salto);
    return;
  }
  guarda = null;
  soltarDesplazamiento();
  if (enElFormulario) { e.stopImmediatePropagation(); irAtras(); }
}

function alTocar(e: MouseEvent) {
  if (repitiendo || (!sucio && !enGuarda()) || e.defaultPrevented || e.button !== 0 || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
  const a = (e.target as Element).closest?.("a[href]");
  if (!(a instanceof HTMLAnchorElement) || a.hasAttribute("download") || (a.target && a.target !== "_self")) return;
  if (!saleDeAqui(a.href, window.location.href)) return;
  const conCambios = !!sucio?.();
  if (!preguntar()) {
    e.preventDefault();
    e.stopPropagation();
    if (e.detail) devolverCursor();
    return;
  }
  if (!enGuarda()) return;
  e.preventDefault();
  e.stopPropagation();
  // Primero se quita la guarda y después se repite el clic, para que Link navegue como siempre.
  void quitarGuarda().then(() => {
    consentido = conCambios;
    repitiendo = true;
    a.click();
    repitiendo = false;
  });
}

function escuchar() {
  window.addEventListener("click", alTocar, true);
  window.addEventListener("popstate", alMoverse, true);
  window.addEventListener("beforeunload", (e) => {
    if (consentido || !sucio?.()) return;
    e.preventDefault();
    e.returnValue = "";
  });
  const sigue = () => { consentido = false; };
  window.addEventListener("pointerdown", sigue, true);
  window.addEventListener("keydown", sigue, true);
  window.addEventListener("mousedown", (e) => {
    antes = document.activeElement as HTMLElement | null;
    conRaton = e.button === 3;
  }, true);
}

// Al cargar el módulo y no al montar un formulario: los oyentes de popstate corren en el orden en que se agregaron,
// y el nuestro tiene que ir antes que el del router para poder frenarlo.
if (typeof window !== "undefined") {
  escuchar();
  // Se recargó la pestaña estando en la guarda: se sigue contando con ella, haya o no formulario.
  if (window.history.state?.__salida) guarda = { url: window.location.href, indice: posicion() };
}

/** Para «Cancelar» y cerrar sesión: pregunta si hace falta y, si se sale, sigue. */
export function salir(seguir: () => void) {
  const conCambios = !!sucio?.();
  if (!preguntar()) { devolverCursor(); return; }
  void quitarGuarda().then(() => {
    consentido = conCambios;
    seguir();
  });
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
    consentido = false;
    return () => { if (sucio === este) sucio = null; };
  }, []);

  useEffect(() => {
    actual.current = cambios;
    if (cambios) ponerGuarda();
  }, [cambios]);

  return {
    reiniciar: setBase,
    terminar(seguir: () => void) {
      // Si mientras guardaba la persona se fue a otra página, no se la trae de vuelta.
      if (window.location.pathname !== ruta.current) return;
      if (sucio === propio.current) sucio = null;
      void quitarGuarda().then(seguir);
    },
  };
}
