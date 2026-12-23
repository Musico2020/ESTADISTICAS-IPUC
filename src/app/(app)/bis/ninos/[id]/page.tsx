"use client";
import Link from "next/link";
import { useCallback, useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { useParams } from "next/navigation";
import { Baby, ArrowLeft, Save, CalendarPlus, Home, AlertCircle } from "lucide-react";
import { Campo, SiNo } from "@/components/ui/Controles";
import { Etiquetas, FalloCarga } from "@/components/ui/Datos";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { hayCambios } from "@/lib/salida";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { cargaFallida, conLimite, falloAlGuardar } from "@/lib/territorio";
import { useTiempoReal } from "@/lib/tiempoReal";
import type { Zona } from "@/lib/tipos";
import { hoyColombia } from "@/lib/fecha";

type Nino = {
  id: string; zona_id: string; creado_por: string; nombre: string; edad: number; parentesco: string | null; telefono: string | null;
  colegio: string | null; grado: string | null; salud: string | null; talla: string | null; escuela_dominical: boolean;
  enfermo: boolean; pide_oracion: boolean; peticion: string | null; entrego_vida: boolean; estado_seguimiento: EstadoSeguimiento; notas: string | null;
  editable: boolean;
  hogares: { id: string; familia: string; direccion: string; calamidad: string | null; creado_por: string } | null;
};
type Visita = { id: string; fecha: string; notas: string | null };
type Ficha = { colegio: string; grado: string; salud: string; talla: string; escuela_dominical: boolean; estado_seguimiento: EstadoSeguimiento; notas: string };

const aFicha = (n: Nino): Ficha => ({
  colegio: n.colegio ?? "", grado: n.grado ?? "", salud: n.salud ?? "", talla: n.talla ?? "",
  escuela_dominical: n.escuela_dominical, estado_seguimiento: n.estado_seguimiento, notas: n.notas ?? "",
});

// Ficha de un niño de BIS: sus datos escolares y de salud, su hogar y las visitas que se le hacen.
export default function FichaNino() {
  const { id } = useParams<{ id: string }>();
  const [n, setN] = useState<Nino | null>(null);
  // La ficha guardada y la que está en pantalla. Mientras sean distintas hay cambios sin guardar y recargar no la toca.
  const [fichas, setFichas] = useState<{ guardada: Ficha; ahora: Ficha } | null>(null);
  const [visitas, setVisitas] = useState<Visita[]>([]);
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [cargado, setCargado] = useState(false);
  const [falloCarga, setFalloCarga] = useState(false);
  const [mensaje, setMensaje] = useState("");
  const [registrando, setRegistrando] = useState(false);
  const [nueva, setNueva] = useState({ fecha: hoyColombia(), notas: "" });

  // Solo se aplica la última respuesta: una carga anterior puede llegar después.
  const turno = useRef(0);
  const cargar = useCallback(async () => {
    const mio = ++turno.current;
    const db = crearClienteNavegador();
    const [r, v, z] = await Promise.all([
      db.from("personas").select("*,editable,hogares(id,familia,direccion,calamidad,creado_por)").eq("id", id).eq("tipo", "integrante").maybeSingle(),
      db.from("visitas").select("id,fecha,notas").eq("persona_id", id).order("fecha", { ascending: false }),
      db.from("zonas").select("*").order("numero"),
    ]);
    if (mio !== turno.current) return;
    const mal = cargaFallida(r, v, z);
    setFalloCarga(mal);
    setCargado(true);
    // Si falló, se queda lo que haya en pantalla.
    if (mal) return;
    const nino = r.data as Nino | null;
    setN(nino);
    if (nino) {
      const cargada = aFicha(nino);
      setFichas((f) => (f && hayCambios(f.guardada, f.ahora) ? f : { guardada: cargada, ahora: cargada }));
    }
    setVisitas((v.data ?? []) as Visita[]);
    setZonas((z.data ?? []) as Zona[]);
  }, [id]);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- carga inicial
    void cargar();
  }, [cargar]);
  useTiempoReal("visitas", cargar);

  const ficha = fichas?.ahora;
  if (!cargado) return <p className="tenue">Cargando...</p>;
  if (!n || !ficha) {
    return falloCarga ? <FalloCarga alReintentar={() => { setCargado(false); void cargar(); }} />
      : <p className="aviso">Esta ficha no existe o no tiene permiso para verla.</p>;
  }
  const zona = zonas.find((z) => z.id === n.zona_id);
  // Corrige la ficha quien puede corregir el hogar; lo calcula la base de datos.
  const editable = n.editable;
  const texto = (t: string) => t.trim() || null;

  async function guardarFicha(e: FormEvent) {
    e.preventDefault();
    const { data, error } = await crearClienteNavegador().from("personas").update({
      colegio: texto(ficha!.colegio), grado: texto(ficha!.grado), salud: texto(ficha!.salud), talla: texto(ficha!.talla),
      escuela_dominical: ficha!.escuela_dominical, estado_seguimiento: ficha!.estado_seguimiento, notas: texto(ficha!.notas),
    }).eq("id", id).select("id");
    // RLS no da error si no deja cambiar la fila: devuelve cero filas.
    const guardada = !error && (data?.length ?? 0) > 0;
    setMensaje(error ? "No se pudo guardar la ficha. Intente de nuevo." : guardada ? "Ficha guardada." : "No tiene permiso para corregir esta ficha.");
    if (!guardada) return;
    // Lo guardado es lo que se envió: si mientras tanto se escribió algo más, sigue como cambio sin guardar.
    setFichas((f) => f && { ...f, guardada: ficha! });
    void cargar();
  }

  async function registrarVisita(e: FormEvent) {
    e.preventDefault();
    if (!nueva.fecha || nueva.fecha > hoyColombia()) { setMensaje("Elija una fecha que no sea futura."); return; }
    setRegistrando(true);
    setMensaje("");
    const enLinea = navigator.onLine;
    const { error, status } = await conLimite((corte) => crearClienteNavegador().from("visitas")
      .insert({ persona_id: id, zona_id: n!.zona_id, fecha: nueva.fecha, notas: nueva.notas.trim() || null }).abortSignal(corte));
    setRegistrando(false);
    if (error) { setMensaje(falloAlGuardar(status, { nuevo: true, enLinea }, "No se pudo registrar la visita.")); return; }
    setMensaje("Visita registrada.");
    setNueva({ fecha: hoyColombia(), notas: "" });
    void cargar();
  }

  const poner = <K extends keyof Ficha>(c: K, v: Ficha[K]) => setFichas((f) => f && { ...f, ahora: { ...f.ahora, [c]: v } });
  const datos: [string, ReactNode][] = [
    ["Edad", `${n.edad} años`], ["Parentesco", n.parentesco ?? "-"], ["Zona", zona?.nombre ?? ""],
    ["Hogar", n.hogares ? <Link key="h" href={`/bis/${n.hogares.id}`}>{n.hogares.familia} · {n.hogares.direccion}</Link> : "-"],
    ["Necesidad del hogar", n.hogares?.calamidad ?? "-"], ["Situación", <Etiquetas key="s" fila={n} />],
    ["Petición de oración", n.pide_oracion ? n.peticion ?? "Sí" : "No"],
  ];

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><Baby size={28} /><span>{n.nombre}</span></h1>
          <p className="tenue">{n.edad} años · {n.hogares?.familia}</p>
        </div>
        <div className="fila">
          <Link href="/bis/ninos" className="boton fantasma"><ArrowLeft size={16} /><span>Volver</span></Link>
          {n.hogares && <Link href={`/bis/${n.hogares.id}`} className="boton secundario"><Home size={16} /><span>Ver hogar</span></Link>}
        </div>
      </div>

      <div className="detalle-rejilla">
        <div className="tabla-envoltura">
          <table><tbody>{datos.map(([e, v]) => <tr key={e}><th scope="row">{e}</th><td>{v}</td></tr>)}</tbody></table>
        </div>
        <form className="tarjeta pila" onSubmit={guardarFicha}>
          <h2><Baby size={20} /><span>Ficha del niño</span></h2>
          <fieldset disabled={!editable} className="pila" style={{ border: 0, gap: 12 }}>
            <div className="rejilla-campos">
              <Campo etiqueta="Colegio"><input value={ficha.colegio} onChange={(e) => poner("colegio", e.target.value)} /></Campo>
              <Campo etiqueta="Grado"><input value={ficha.grado} onChange={(e) => poner("grado", e.target.value)} /></Campo>
              <Campo etiqueta="Talla de ropa"><input value={ficha.talla} onChange={(e) => poner("talla", e.target.value)} /></Campo>
              <Campo etiqueta="Seguimiento">
                <select value={ficha.estado_seguimiento} onChange={(e) => poner("estado_seguimiento", e.target.value as EstadoSeguimiento)}>
                  {Object.entries(ETIQUETA_ESTADO).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
                </select>
              </Campo>
            </div>
            <Campo etiqueta="Salud o necesidades especiales"><input value={ficha.salud} onChange={(e) => poner("salud", e.target.value)} /></Campo>
            <div className="campo"><span>¿Va a la escuela dominical?</span><SiNo etiqueta="Escuela dominical" valor={ficha.escuela_dominical} alCambiar={(v) => poner("escuela_dominical", v)} /></div>
            <Campo etiqueta="Notas"><textarea value={ficha.notas} onChange={(e) => poner("notas", e.target.value)} /></Campo>
            {editable && <button className="boton"><Save size={16} /><span>Guardar ficha</span></button>}
          </fieldset>
          {!editable && <p className="tenue"><AlertCircle size={14} style={{ verticalAlign: -2 }} /> Solo quien registró el hogar o su coordinación puede corregir la ficha.</p>}
        </form>
      </div>

      <section className="tarjeta pila">
        <h2><CalendarPlus size={20} /><span>Visitas al niño ({visitas.length})</span></h2>
        {visitas.length === 0 ? <p className="tenue">Todavía no hay visitas registradas.</p> : (
          <ol className="linea-tiempo">{visitas.map((v) => <li key={v.id}><b>{v.fecha}</b><span>{v.notas ?? "Sin notas"}</span></li>)}</ol>
        )}
        <form className="pila" onSubmit={registrarVisita} style={{ gap: 10 }} inert={registrando}>
          <div className="rejilla-campos">
            <label className="campo"><span>Fecha de la visita</span><input type="date" value={nueva.fecha} onChange={(e) => setNueva({ ...nueva, fecha: e.target.value })} /></label>
            <label className="campo"><span>Notas</span><input value={nueva.notas} placeholder="Cómo está el niño, qué se hizo" onChange={(e) => setNueva({ ...nueva, notas: e.target.value })} /></label>
          </div>
          <button className="boton secundario" style={{ alignSelf: "flex-start" }} disabled={registrando}><CalendarPlus size={16} /><span>{registrando ? "Registrando..." : "Registrar visita"}</span></button>
        </form>
      </section>
      {mensaje && <p className="aviso" role="status">{mensaje}</p>}
    </div>
  );
}
