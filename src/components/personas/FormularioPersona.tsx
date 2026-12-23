"use client";
import { useMemo, useState, type FormEvent } from "react";
import CampoDireccion from "@/components/ui/CampoDireccion";
import { usePerfil } from "@/components/ContextoPerfil";
import { Campo, SiNo } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, Guardado, LineaContexto, Plegable, SelectorZona, useGuardado, usePrimerError, ZonaFija } from "@/components/ui/Formulario";
import { useSalida } from "@/components/ui/Salida";
import UbicacionCasa from "@/components/ui/UbicacionCasa";
import { avisoCambioZona, zonaDePunto } from "@/lib/mapa/zonaDePunto";
import { aFilaPersona, ETIQUETA_ESTADO, personaVacia, validarPersona, type DatosPersona, type ErroresPersona, type EstadoSeguimiento } from "@/lib/persona/validar";
import { eligeZona, zonasPermitidas } from "@/lib/roles";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { conLimite, falloAlGuardar, FALLO_ZONAS, useTerritorio } from "@/lib/territorio";

type Props = { inicial?: DatosPersona; personaId?: string; cultoId?: string | null; alGuardar: (id: string) => void };

export default function FormularioPersona({ inicial, personaId, cultoId = null, alGuardar }: Props) {
  const perfil = usePerfil();
  const puedeElegir = eligeZona(perfil);
  const [d, setD] = useState<DatosPersona>(() => inicial ?? personaVacia(perfil.zona_id ?? "", cultoId));
  const { zonas, sectores, fallo } = useTerritorio();
  const { formulario, irAlError } = usePrimerError();
  const [vuelta, setVuelta] = useState(0);
  const guardado = useGuardado(d);
  const salida = useSalida(d);
  const [errores, setErrores] = useState<ErroresPersona>({});
  const [aviso, setAviso] = useState("");
  const [avisoPunto, setAvisoPunto] = useState("");
  const [enviando, setEnviando] = useState(false);

  const permitidas = useMemo(() => zonasPermitidas(perfil, zonas), [perfil, zonas]);
  const marcador = useMemo(() => (d.lat !== null && d.lon !== null ? { lat: d.lat, lon: d.lon } : null), [d.lat, d.lon]);
  const quitarError = (c: keyof DatosPersona) => setErrores((e) => (e[c] ? { ...e, [c]: undefined } : e));
  const poner = <K extends keyof DatosPersona>(c: K, v: DatosPersona[K]) => { setD((a) => ({ ...a, [c]: v })); quitarError(c); };

  function ubicar(lat: number, lon: number) {
    const zona = zonaDePunto(permitidas, lat, lon);
    setD((a) => ({ ...a, lat, lon, zona_id: puedeElegir && zona ? zona.id : a.zona_id }));
    setAvisoPunto(puedeElegir && zona && zona.id !== d.zona_id ? avisoCambioZona(zona.nombre) : "");
    quitarError("zona_id");
  }

  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarPersona(d);
    setErrores(encontrados);
    guardado.ocultar();
    setAviso("");
    if (Object.keys(encontrados).length) { irAlError(); return; }
    setEnviando(true);
    const enLinea = navigator.onLine;
    const db = crearClienteNavegador();
    const fila = aFilaPersona(d);
    const r = await conLimite((corte) => (personaId
      ? db.from("personas").update(fila).eq("id", personaId).select("id").abortSignal(corte).single()
      : db.from("personas").insert(fila).select("id").abortSignal(corte).single()));
    if (r.error || !r.data) {
      setEnviando(false);
      const sinPermiso = personaId ? "No tiene permiso para corregir este registro." : "No tiene permiso para guardar esta ficha.";
      setAviso(r.error?.code === "42501" ? sinPermiso : falloAlGuardar(r.status, { nuevo: !personaId, enLinea }));
      return;
    }
    // Al salir sigue quieto hasta que cambie la página: así no se guarda dos veces.
    if (!otro) { const id = r.data.id; salida.terminar(() => alGuardar(id)); return; }
    setEnviando(false);
    const vacio = personaVacia(d.zona_id, cultoId);
    setD(vacio);
    guardado.mostrar(vacio);
    salida.reiniciar(vacio);
    setAvisoPunto("");
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }

  const texto = (c: keyof DatosPersona, etiqueta: string, extra: { tipo?: string; ayuda?: string } = {}) => (
    <Campo etiqueta={etiqueta} error={errores[c]}>
      <input name={c} type={extra.tipo ?? "text"} inputMode={extra.tipo === "tel" ? "tel" : c === "edad" ? "numeric" : undefined}
        placeholder={extra.ayuda} value={String(d[c] ?? "")} onChange={(e) => poner(c, e.target.value as never)} />
    </Campo>
  );
  const area = (c: keyof DatosPersona, etiqueta: string, ayuda?: string) => (
    <Campo etiqueta={etiqueta} error={errores[c]}>
      <textarea name={c} placeholder={ayuda} value={String(d[c] ?? "")} onChange={(e) => poner(c, e.target.value as never)} />
    </Campo>
  );
  const sino = (c: "enfermo" | "pide_oracion" | "entrego_vida", etiqueta: string) => (
    <div className="campo"><span>{etiqueta}</span><SiNo etiqueta={etiqueta} valor={d[c]} alCambiar={(v) => poner(c, v)} /></div>
  );

  const nombreZona = zonas.find((z) => z.id === d.zona_id)?.nombre;

  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate inert={enviando}>
      <Guardado visible={guardado.visible}>Ficha guardada. Ya puede registrar la siguiente.</Guardado>

      {puedeElegir ? (
        <LineaContexto texto={nombreZona ?? "Elija la zona"} abierta={!d.zona_id}>
          <SelectorZona zonas={permitidas} valor={d.zona_id} nombre={nombreZona} puedeElegir error={errores.zona_id}
            alCambiar={(z) => { poner("zona_id", z); setAvisoPunto(""); }} />
        </LineaContexto>
      ) : <ZonaFija valor={d.zona_id} nombre={nombreZona} error={errores.zona_id} />}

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
        <UbicacionCasa zonas={zonas} sectores={sectores} marcador={marcador} aviso={avisoPunto} zonaId={d.zona_id} alUbicar={(lat, lon) => ubicar(lat, lon)} />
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
        abierto={!!inicial && !!(inicial.entrego_vida || inicial.notas || inicial.estado_seguimiento !== "nuevo")}>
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
}
