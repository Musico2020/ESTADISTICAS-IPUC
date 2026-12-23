"use client";
import { useEffect, useMemo, useState, type FormEvent } from "react";
import { X } from "lucide-react";
import MapaDinamico from "@/components/MapaDinamico";
import { usePerfil } from "@/components/ContextoPerfil";
import { Campo, ContadorFila, Falta } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, Guardado, LineaContexto, Plegable, SelectorZona, useGuardado, usePrimerError } from "@/components/ui/Formulario";
import { useSalida } from "@/components/ui/Salida";
import { hoyColombia, textoFecha } from "@/lib/fecha";
import { construirCasos, reporteVacio, validarReporte, type DatosReporte, type Errores } from "@/lib/reporte/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { eligeZona, zonasPermitidas } from "@/lib/roles";
import { conLimite, falloAlGuardar, FALLO_ZONAS } from "@/lib/territorio";
import { ETIQUETA_DIFICULTAD, type Dificultad, type Manzana, type Zona } from "@/lib/tipos";

type Props = { inicial?: DatosReporte; reporteId?: string; alGuardar: (id: string) => void };

export default function FormularioReporte({ inicial, reporteId, alGuardar }: Props) {
  const perfil = usePerfil();
  const puedeElegir = eligeZona(perfil);
  const nuevo = (zona_id: string, fecha_jornada: string): DatosReporte => ({
    ...reporteVacio(), zona_id, fecha_jornada,
    responsable_nombre: perfil.rol === "usuario" ? "" : perfil.nombre_completo,
    coordinador_nombre: perfil.rol === "usuario" ? "" : perfil.nombre_completo,
  });
  const [d, setD] = useState<DatosReporte>(() => inicial ?? nuevo(perfil.zona_id ?? "", hoyColombia()));
  const { formulario, irAlError } = usePrimerError();
  const [vuelta, setVuelta] = useState(0);
  const guardado = useGuardado(d);
  const salida = useSalida(d);
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [manzanas, setManzanas] = useState<Manzana[]>([]);
  const [errores, setErrores] = useState<Errores>({});
  const [falloEnvio, setFalloEnvio] = useState("");
  const [enviando, setEnviando] = useState(false);

  useEffect(() => {
    const db = crearClienteNavegador();
    void Promise.all([
      db.from("zonas").select("*").order("numero"),
      db.from("manzanas").select("*").order("codigo"),
    ]).then(([z, m]) => {
      if (z.error || m.error) {
        setFalloEnvio(FALLO_ZONAS);
        return;
      }
      setZonas(z.data as Zona[]);
      setManzanas(m.data as Manzana[]);
    });
  }, []);

  const poner = <K extends keyof DatosReporte>(c: K, v: DatosReporte[K]) => {
    setD((a) => ({ ...a, [c]: v }));
    setErrores((e) => (e[c] ? { ...e, [c]: undefined } : e));
  };
  const seleccion = useMemo(() => new Set(d.manzanas), [d.manzanas]);
  const manzanasZona = useMemo(() => manzanas.filter((m) => m.zona_id === d.zona_id), [manzanas, d.zona_id]);
  const zonasVisibles = useMemo(() => zonas.filter((z) => z.id === d.zona_id), [zonas, d.zona_id]);
  const sinEstados = useMemo(() => [], []);

  const manzanasElegidas = useMemo(
    () => manzanas.filter((m) => seleccion.has(m.id)),
    [manzanas, seleccion]
  );

  const alternar = useMemo(() => (m: Manzana) => {
    setD((a) => ({ ...a, manzanas: a.manzanas.includes(m.id) ? a.manzanas.filter((x) => x !== m.id) : [...a.manzanas, m.id] }));
    setErrores((e) => ({ ...e, manzanas: undefined }));
  }, []);

  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarReporte(d);
    setErrores(encontrados);
    guardado.ocultar();
    setFalloEnvio("");
    if (Object.keys(encontrados).length) { irAlError(); return; }
    setEnviando(true);
    const enLinea = navigator.onLine;
    const { data, error, status } = await conLimite((corte) => crearClienteNavegador().rpc("guardar_reporte", {
      p_id: reporteId ?? null,
      p_reporte: {
        zona_id: d.zona_id,
        responsable_nombre: d.responsable_nombre.trim(),
        coordinador_nombre: d.coordinador_nombre.trim(),
        fecha_jornada: d.fecha_jornada,
        direccion: d.direccion.trim() || null,
        hogares_visitados: +d.hogares_visitados,
        personas_contactadas: +d.personas_contactadas,
        personas_aceptan_visita: +d.personas_aceptan_visita,
        nombres_visita: d.nombres_visita.trim() || null,
        resultado_espiritual: d.resultado_espiritual.trim(),
        evangelismo_ninos: d.evangelismo_ninos,
        ninos_alcanzados: d.evangelismo_ninos ? +d.ninos_alcanzados : null,
        receptividad: +d.receptividad,
        dificultad: d.dificultad,
        dificultad_otra: d.dificultad === "otra" ? d.dificultad_otra.trim() : null,
        sugerencias: d.sugerencias.trim() || null,
      },
      p_manzanas: d.manzanas,
      p_casos: construirCasos(d),
    }).abortSignal(corte));
    if (error) {
      setEnviando(false);
      const sinPermiso = reporteId ? "No tiene permiso para corregir este registro." : "No tiene permiso para guardar esta jornada.";
      setFalloEnvio(error.code === "42501" ? sinPermiso : falloAlGuardar(status, { nuevo: !reporteId, enLinea }));
      return;
    }
    // Al salir sigue quieto hasta que cambie la página: así no se guarda dos veces.
    if (!otro) { salida.terminar(() => alGuardar(data as string)); return; }
    setEnviando(false);
    const vacio = nuevo(d.zona_id, d.fecha_jornada);
    setD(vacio);
    guardado.mostrar(vacio);
    salida.reiniciar(vacio);
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }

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
  const ninos = d.ninos_alcanzados === "" ? "Falta" : `${+d.ninos_alcanzados} ${+d.ninos_alcanzados === 1 ? "niño" : "niños"}`;

  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate inert={enviando}>
      <Guardado visible={guardado.visible}>Jornada guardada. Ya puede registrar la siguiente.</Guardado>

      <LineaContexto texto={`${textoFecha(d.fecha_jornada)}, ${zonaActual?.nombre ?? "elija la zona"}`} abierta={!d.zona_id}>
        <Campo etiqueta="Fecha de la jornada" error={errores.fecha_jornada}>
          <input name="fecha_jornada" type="date" value={d.fecha_jornada} onChange={(e) => poner("fecha_jornada", e.target.value)} />
        </Campo>
        <SelectorZona zonas={zonasPermitidas(perfil, zonas)} valor={d.zona_id} nombre={zonaActual?.nombre} puedeElegir={puedeElegir && !reporteId} error={errores.zona_id}
          alCambiar={(zona_id) => { setD((a) => ({ ...a, zona_id, manzanas: [] })); setErrores((e) => ({ ...e, zona_id: undefined })); }} />
      </LineaContexto>

      <section className="tarjeta pila campo manzanas">
        <h2>Manzanas trabajadas</h2>
        {d.zona_id ? (
          <>
            <p className="tenue">Toque en el mapa las manzanas evangelizadas.</p>
            {/* Si faltan manzanas, el foco llega aquí. La clave encuadra de nuevo al cambiar de zona. */}
            <div data-foco tabIndex={-1} role="group" aria-label="Manzanas trabajadas">
              <MapaDinamico key={d.zona_id} zonas={zonasVisibles} manzanas={manzanasZona} estados={sinEstados} seleccion={seleccion} alTocar={alternar} />
            </div>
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
              <button key={n} type="button" data-foco={n === "1" || undefined} aria-pressed={d.receptividad === n} onClick={() => poner("receptividad", n)}>{n}</button>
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

      <Plegable titulo="Evangelismo a niños" resumen={d.evangelismo_ninos ? ninos : "Opcional"} error={!!errores.ninos_alcanzados}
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
}
