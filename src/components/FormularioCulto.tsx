"use client";
import { useMemo, useState, type FormEvent } from "react";
import { AlertCircle } from "lucide-react";
import CasasRecientes from "@/components/CasasRecientes";
import { usePerfil } from "@/components/ContextoPerfil";
import CampoDireccion from "@/components/ui/CampoDireccion";
import { Campo, ContadorFila, SiNo } from "@/components/ui/Controles";
import { BarraGuardar, esOtro, Guardado, LineaContexto, Plegable, SelectorZona, useGuardado, usePrimerError } from "@/components/ui/Formulario";
import { useSalida } from "@/components/ui/Salida";
import UbicacionCasa from "@/components/ui/UbicacionCasa";
import { avisoCasa, duenoAlElegir } from "@/lib/culto/casa";
import type { CasaReciente } from "@/lib/culto/recientes";
import { aFilaCulto, cultoVacio, validarCulto, type DatosCulto, type ErroresCulto } from "@/lib/culto/validar";
import { textoFecha } from "@/lib/fecha";
import { avisoCambioZona, zonaDePunto } from "@/lib/mapa/zonaDePunto";
import { eligeZona, zonasPermitidas } from "@/lib/roles";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { conLimite, falloAlGuardar, FALLO_ZONAS, useTerritorio } from "@/lib/territorio";

type Props = { inicial?: DatosCulto; cultoId?: string; conNombre?: { hermanos: number; amigos: number }; alGuardar: (id: string) => void };
const entero = (t: string) => (/^\d+$/.test(t) ? +t : 0);
const contar = (n: number, palabra: string) => `${n} ${palabra}${n === 1 ? "" : "s"}`;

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
  const guardado = useGuardado(d);
  const salida = useSalida(d);
  // La casa reciente de la que salió el punto, y el dueño que puso una de ellas (no la persona).
  const [casaDelPunto, setCasaDelPunto] = useState<CasaReciente | null>(null);
  const [duenoPuesto, setDuenoPuesto] = useState("");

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
    setCasaDelPunto(null);
    quitarError("ubicacion");
    if (zonaFinal) quitarError("zona_id");
    setAvisoPunto(avisoFuera(zonaFinal, lat, lon) || (zona && zonaFinal !== d.zona_id ? avisoCambioZona(zona.nombre) : ""));
  }

  function avisoFuera(zonaId: string, lat: number, lon: number) {
    if (zonaDePunto(permitidas, lat, lon)?.id === zonaId) return "";
    const nombre = permitidas.find((z) => z.id === zonaId)?.nombre ?? "sus zonas";
    return `La ubicación queda fuera de ${nombre}. Verifique el punto en el mapa antes de guardar.`;
  }

  // Al cambiar la zona a mano, el aviso se revisa contra la zona nueva.
  function cambiarZona(zonaId: string) {
    poner("zona_id", zonaId);
    setAvisoPunto(zonaId && d.lat !== null && d.lon !== null ? avisoFuera(zonaId, d.lat, d.lon) : "");
  }

  function elegirCasa(c: CasaReciente) {
    setD((a) => ({ ...a, direccion: c.direccion, dueno_casa: duenoAlElegir(c.dueno_casa, a.dueno_casa, duenoPuesto), lat: c.lat, lon: c.lon, precision_m: null }));
    if (c.dueno_casa) setDuenoPuesto(c.dueno_casa);
    setCasaDelPunto(c);
    setErrores((e) => ({ ...e, direccion: undefined, ubicacion: undefined }));
    setAvisoPunto("");
  }

  async function enviar(e: FormEvent) {
    e.preventDefault();
    const otro = esOtro(e);
    const encontrados = validarCulto(d);
    setErrores(encontrados);
    guardado.ocultar();
    setAviso("");
    if (Object.keys(encontrados).length) { irAlError(); return; }
    setEnviando(true);
    const enLinea = navigator.onLine;
    // Al corregir no se manda la lista (null): los nombres se quedan como están y la base suma los totales.
    const r = await conLimite((corte) => crearClienteNavegador()
      .rpc("guardar_culto", { p_culto: aFilaCulto(d, cultoId), p_asistentes: cultoId ? null : [] }).abortSignal(corte));
    if (r.error || !r.data) {
      setEnviando(false);
      const sinPermiso = cultoId ? "No tiene permiso para corregir este registro." : "No tiene permiso para guardar este culto.";
      setAviso(r.error?.code === "42501" ? sinPermiso : falloAlGuardar(r.status, { nuevo: !cultoId, enLinea }));
      return;
    }
    // Al salir sigue quieto hasta que cambie la página: así no se guarda dos veces.
    if (!otro) { salida.terminar(() => alGuardar(r.data as string)); return; }
    setEnviando(false);
    const vacio = { ...cultoVacio(d.zona_id), fecha: d.fecha };
    setD(vacio);
    guardado.mostrar(vacio);
    salida.reiniciar(vacio);
    setAvisoPunto("");
    setCasaDelPunto(null);
    setDuenoPuesto("");
    setVuelta((n) => n + 1);
    window.scrollTo({ top: 0 });
  }

  const hermanos = entero(d.hermanos_sin_nombre) + (conNombre?.hermanos ?? 0);
  const amigos = entero(d.amigos_sin_nombre) + (conNombre?.amigos ?? 0);
  const total = hermanos + amigos + entero(d.ninos);
  const otraCasa = avisoCasa(casaDelPunto, d.direccion);

  return (
    <form ref={formulario} key={vuelta} className="formulario" onSubmit={enviar} noValidate inert={enviando}>
      <Guardado visible={guardado.visible}>Culto guardado. Ya puede registrar el siguiente.</Guardado>

      <LineaContexto texto={`${textoFecha(d.fecha)}, ${nombreZona ?? "elija la zona"}`} abierta={!d.zona_id}>
        <Campo etiqueta="Fecha del culto" error={errores.fecha}>
          <input name="fecha" type="date" value={d.fecha} onChange={(e) => poner("fecha", e.target.value)} />
        </Campo>
        <SelectorZona zonas={permitidas} valor={d.zona_id} nombre={nombreZona} puedeElegir={puedeElegir} error={errores.zona_id} alCambiar={cambiarZona} />
      </LineaContexto>

      <section className="tarjeta pila">
        <h2>La casa</h2>
        {!cultoId && <CasasRecientes zonaId={d.zona_id} elegida={d.direccion} alElegir={elegirCasa} />}
        <CampoDireccion etiqueta="Dirección de la casa" ayuda="Ej: Calle 18B # 19-30" valor={d.direccion} error={errores.direccion}
          alCambiar={(v) => poner("direccion", v)} alUbicar={(lat, lon) => ubicar(lat, lon, null)} />
        {otraCasa && <p className="aviso" role="status"><AlertCircle size={18} /><span>{otraCasa}</span></p>}
        <UbicacionCasa zonas={zonas} sectores={sectores} marcador={marcador} precision={d.precision_m} error={errores.ubicacion} aviso={avisoPunto} zonaId={d.zona_id} alUbicar={ubicar} />
      </section>

      <section className="tarjeta pila">
        <h2>Asistencia y ofrenda</h2>
        {conNombre && conNombre.hermanos + conNombre.amigos > 0 && (
          <p className="tenue">En la lista hay {contar(conNombre.hermanos, "hermano")} y {contar(conNombre.amigos, "amigo")} con nombre. Los nombres se corrigen desde la app.</p>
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
