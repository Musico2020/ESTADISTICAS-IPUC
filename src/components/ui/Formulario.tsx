"use client";
import { useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { AlertCircle, CheckCircle2, ChevronDown, Layers } from "lucide-react";
import { Campo, Falta } from "@/components/ui/Controles";
import type { Zona } from "@/lib/tipos";

/** Al fallar la revisión, abre todo lo plegado que tenga errores, baja hasta el primero y pone el cursor en su campo. */
export function usePrimerError() {
  const formulario = useRef<HTMLFormElement>(null);
  const [intento, setIntento] = useState(0);
  useEffect(() => {
    const faltas = [...((intento && formulario.current?.querySelectorAll<HTMLElement>("[data-falta]")) || [])];
    const falta = faltas[0];
    if (!falta) return;
    // Primero se abren todas: al crecer la página cambia el sitio del primer error.
    for (const f of faltas) for (let d = f.closest("details"); d; d = d.parentElement?.closest("details") ?? null) d.open = true;
    falta.scrollIntoView({ block: "center" });
    // [data-foco] marca el control de una parte sin campo propio (la ubicación: el mapa trae sus propios input ocultos).
    const campo = falta.closest(".campo");
    (campo?.querySelector<HTMLElement>("[data-foco]") ?? campo?.querySelector<HTMLElement>("input, select, textarea"))?.focus({ preventScroll: true });
  }, [intento]);
  return { formulario, irAlError: () => setIntento((n) => n + 1) };
}

/** Si se envió con «Guardar y registrar otro». */
export const esOtro = (e: FormEvent) => (e.nativeEvent as SubmitEvent).submitter?.getAttribute("value") === "otro";

/**
 * Aviso de «Guardar y registrar otro». Recuerda el formulario vacío que se dejó: con el primer cambio los datos
 * ya son otros y el aviso se va. Al volver a guardar se quita con ocultar().
 */
export function useGuardado<T>(datos: T) {
  const [vacio, setVacio] = useState<T | null>(null);
  return { visible: datos === vacio, mostrar: (nuevo: T) => setVacio(() => nuevo), ocultar: () => setVacio(null) };
}

export function Guardado({ visible, children }: { visible: boolean; children: ReactNode }) {
  return visible ? <p className="exito-box" role="status"><CheckCircle2 size={18} /><span>{children}</span></p> : null;
}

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

/** La zona de una cuenta que no la elige: en el sitio de LineaContexto y con su aspecto, sin nada que abrir. */
export function ZonaFija({ valor, nombre, error }: { valor: string; nombre?: string; error?: string }) {
  return <div className="contexto"><p><b>{nombre ?? (valor ? "..." : "Sin zona")}</b></p><Falta>{error}</Falta></div>;
}

export function SelectorZona({ zonas, valor, nombre, puedeElegir, error, alCambiar }: {
  zonas: Zona[]; valor: string; nombre?: string; puedeElegir: boolean; error?: string; alCambiar: (id: string) => void;
}) {
  if (!puedeElegir) return <div className="campo"><span><Layers size={16} /> Zona</span><b>{nombre ?? "..."}</b><Falta>{error}</Falta></div>;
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
  // Al llegar con Tab a un texto largo el navegador solo muestra el cursor: se sube entero por encima de la barra.
  useEffect(() => {
    const subir = (e: KeyboardEvent) => {
      if (e.key === "Tab" && e.target instanceof HTMLTextAreaElement) e.target.scrollIntoView({ block: "nearest" });
    };
    document.addEventListener("keyup", subir);
    return () => document.removeEventListener("keyup", subir);
  }, []);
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
