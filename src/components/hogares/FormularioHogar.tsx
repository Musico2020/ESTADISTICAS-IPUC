"use client";
import { useMemo, useState, type FormEvent } from "react";
import { Baby, ShieldCheck, Trash2, UserPlus } from "lucide-react";
import CampoDireccion from "@/components/ui/CampoDireccion";
import { usePerfil } from "@/components/ContextoPerfil";
import { Campo, Falta, SiNo } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, Guardado, LineaContexto, Plegable, SelectorZona, useGuardado, usePrimerError, ZonaFija } from "@/components/ui/Formulario";
import { useSalida } from "@/components/ui/Salida";
import UbicacionCasa from "@/components/ui/UbicacionCasa";
import {
  aParametrosHogar, esMenor, hayMenores, hogarVacio, integranteVacio, PARENTESCOS, validarHogar,
  type DatosHogar, type ErroresHogar, type Integrante,
} from "@/lib/hogar/validar";
import { avisoCambioZona, zonaDePunto } from "@/lib/mapa/zonaDePunto";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { eligeZona, zonasPermitidas } from "@/lib/roles";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { conLimite, falloAlGuardar, FALLO_ZONAS, useTerritorio } from "@/lib/territorio";

type Props = { inicial?: DatosHogar; cultoId?: string | null; alGuardar: (id: string) => void };
type CampoHogar = Exclude<keyof DatosHogar, "integrantes">;

export default function FormularioHogar({ inicial, cultoId = null, alGuardar }: Props) {
  const perfil = usePerfil();
  const puedeElegir = eligeZona(perfil);
  const [d, setD] = useState<DatosHogar>(() => inicial ?? hogarVacio(perfil.zona_id ?? "", cultoId));
  const { zonas, sectores, fallo } = useTerritorio();
  const { formulario, irAlError } = usePrimerError();
  const [vuelta, setVuelta] = useState(0);
  const guardado = useGuardado(d);
  const salida = useSalida(d);
  const [errores, setErrores] = useState<ErroresHogar>({});
  const [aviso, setAviso] = useState("");
  const [avisoPunto, setAvisoPunto] = useState("");
  const [enviando, setEnviando] = useState(false);
  // Clave fija de cada integrante: al quitar uno, los demás conservan abierto o cerrado su «Más datos».
  const [claves, setClaves] = useState(() => d.integrantes.map((_, n) => n));

  const permitidas = useMemo(() => zonasPermitidas(perfil, zonas), [perfil, zonas]);
  const marcador = useMemo(() => (d.lat !== null && d.lon !== null ? { lat: d.lat, lon: d.lon } : null), [d.lat, d.lon]);
  const nombreZona = zonas.find((z) => z.id === d.zona_id)?.nombre;
  const menores = d.integrantes.filter(esMenor).length;

  const poner = <K extends CampoHogar>(c: K, v: DatosHogar[K]) => {
    setD((a) => ({ ...a, [c]: v }));
    setErrores((e) => (e[c] ? { ...e, [c]: undefined } : e));
  };
  const ponerIntegrante = <K extends keyof Integrante>(n: number, c: K, v: Integrante[K]) => {
    setD((a) => ({ ...a, integrantes: a.integrantes.map((i, k) => (k === n ? { ...i, [c]: v } : i)) }));
    setErrores((e) => {
      const por = e.porIntegrante?.map((x, k) => (k === n ? { ...x, [c]: undefined } : x));
      return { ...e, porIntegrante: por, autorizacion_menores: c === "edad" ? undefined : e.autorizacion_menores };
    });
  };
  const agregar = () => {
    setD((a) => ({ ...a, integrantes: [...a.integrantes, integranteVacio()] }));
    setClaves((c) => [...c, Math.max(-1, ...c) + 1]);
    setErrores((e) => ({ ...e, integrantes: undefined }));
  };
  const quitar = (n: number) => {
    // Un integrante ya guardado se borra con su ficha y sus visitas al guardar la corrección: se pregunta antes.
    const { id, nombre } = d.integrantes[n];
    if (id) {
      const quien = nombre.trim() || inicial?.integrantes.find((i) => i.id === id)?.nombre.trim() || `Integrante ${n + 1}`;
      if (!window.confirm(`¿Quitar a ${quien}? Al guardar la corrección se borrará su ficha y sus visitas.`)) return;
    }
    setD((a) => ({ ...a, integrantes: a.integrantes.filter((_, k) => k !== n) }));
    setClaves((c) => c.filter((_, k) => k !== n));
    setErrores((e) => ({ ...e, porIntegrante: e.porIntegrante?.filter((_, k) => k !== n) }));
  };

  function ubicar(lat: number, lon: number, precision: number | null = null) {
    const zona = zonaDePunto(permitidas, lat, lon);
    setD((a) => ({ ...a, lat, lon, precision_m: precision, zona_id: puedeElegir && zona ? zona.id : a.zona_id }));
    setAvisoPunto(puedeElegir && zona && zona.id !== d.zona_id ? avisoCambioZona(zona.nombre) : "");
    setErrores((e) => ({ ...e, zona_id: undefined }));
  }

  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarHogar(d);
    setErrores(encontrados);
    guardado.ocultar();
    setAviso("");
    if (Object.values(encontrados).some(Boolean)) { irAlError(); return; }
    setEnviando(true);
    const enLinea = navigator.onLine;
    const { data, error, status } = await conLimite((corte) => crearClienteNavegador().rpc("guardar_hogar", aParametrosHogar(d)).abortSignal(corte));
    if (error || !data) {
      setEnviando(false);
      const sinPermiso = d.id ? "No tiene permiso para corregir este registro." : "No tiene permiso para guardar este hogar.";
      setAviso(error?.code === "42501" ? sinPermiso : falloAlGuardar(status, { nuevo: !d.id, enLinea }));
      return;
    }
    // Al salir sigue quieto hasta que cambie la página: así no se guarda dos veces.
    if (!otro) { const id = data as string; salida.terminar(() => alGuardar(id)); return; }
    setEnviando(false);
    const vacio = hogarVacio(d.zona_id, cultoId);
    setD(vacio);
    guardado.mostrar(vacio);
    salida.reiniciar(vacio);
    setAvisoPunto("");
    setClaves([0]);
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }

  const errorDe = (n: number, c: keyof Integrante) => errores.porIntegrante?.[n]?.[c];

  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate inert={enviando}>
      <Guardado visible={guardado.visible}>Hogar guardado. Ya puede registrar el siguiente.</Guardado>

      {puedeElegir ? (
        <LineaContexto texto={nombreZona ?? "Elija la zona"} abierta={!d.zona_id}>
          <SelectorZona zonas={permitidas} valor={d.zona_id} nombre={nombreZona} puedeElegir error={errores.zona_id}
            alCambiar={(z) => { poner("zona_id", z); setAvisoPunto(""); }} />
        </LineaContexto>
      ) : <ZonaFija valor={d.zona_id} nombre={nombreZona} error={errores.zona_id} />}

      <section className="tarjeta pila">
        <h2>El hogar</h2>
        <Campo etiqueta="Familia" error={errores.familia}>
          <input name="familia" placeholder="Ej: Familia Pérez Gómez" value={d.familia} onChange={(e) => poner("familia", e.target.value)} />
        </Campo>
        <CampoDireccion etiqueta="Dirección" ayuda="Ej: Calle 17 # 20-15" valor={d.direccion} error={errores.direccion}
          alCambiar={(v) => poner("direccion", v)} alUbicar={(lat, lon) => ubicar(lat, lon)} />
        <UbicacionCasa zonas={zonas} sectores={sectores} marcador={marcador} precision={d.precision_m} aviso={avisoPunto} zonaId={d.zona_id} alUbicar={ubicar} />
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
          <fieldset key={claves[n]} className="integrante" aria-label={`Integrante ${n + 1}`}>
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
              abierto={!!i.id && (i.enfermo || i.pide_oracion || i.entrego_vida || i.escuela_dominical || i.estado_seguimiento !== "nuevo"
                || !!(i.telefono || i.colegio || i.grado || i.talla || i.salud))}>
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
        abierto={!!inicial && !!(inicial.calamidad || inicial.pide_oracion || inicial.notas || inicial.estado_seguimiento !== "nuevo")}>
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
}
