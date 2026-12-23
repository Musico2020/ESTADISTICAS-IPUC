"use client";
import type { Polygon } from "geojson";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from "react";
import { useParams, useRouter } from "next/navigation";
import { Pencil, Trash2, CalendarPlus, Crosshair, Home, Users, ArrowLeft } from "lucide-react";
import { usePerfil } from "@/components/ContextoPerfil";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import { salir } from "@/components/ui/Salida";
import FormularioHogar from "@/components/hogares/FormularioHogar";
import { Avatar, Etiquetas, FalloCarga } from "@/components/ui/Datos";
import { useGps } from "@/lib/gps";
import type { DatosHogar, Integrante } from "@/lib/hogar/validar";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { cargaFallida, conLimite, falloAlGuardar } from "@/lib/territorio";
import { useTiempoReal } from "@/lib/tiempoReal";
import type { Zona } from "@/lib/tipos";
import { fechaColombia, hoyColombia } from "@/lib/fecha";

type Miembro = {
  id: string; nombre: string; edad: number | null; parentesco: string | null; telefono: string | null; enfermo: boolean;
  pide_oracion: boolean; peticion: string | null; entrego_vida: boolean; estado_seguimiento: EstadoSeguimiento;
  colegio: string | null; grado: string | null; salud: string | null; talla: string | null; escuela_dominical: boolean;
};
type Hogar = {
  id: string; zona_id: string; creado_por: string; creado_en: string; familia: string; direccion: string; lat: number | null; lon: number | null;
  precision_m: number | null; telefono: string | null; calamidad: string | null; pide_oracion: boolean; peticion: string | null; atendio: string | null;
  autorizacion_menores: boolean; estado_seguimiento: EstadoSeguimiento; notas: string | null; culto_id: string | null; personas: Miembro[];
  casa: Polygon | null; editable: boolean;
};
type Visita = { id: string; fecha: string; notas: string | null; lat: number | null; lon: number | null };

const aDatos = (h: Hogar): DatosHogar => ({
  id: h.id, zona_id: h.zona_id, familia: h.familia, direccion: h.direccion, lat: h.lat, lon: h.lon, precision_m: h.precision_m,
  telefono: h.telefono ?? "", calamidad: h.calamidad ?? "", pide_oracion: h.pide_oracion, peticion: h.peticion ?? "", atendio: h.atendio ?? "",
  autorizacion_menores: h.autorizacion_menores, estado_seguimiento: h.estado_seguimiento, notas: h.notas ?? "", culto_id: h.culto_id,
  integrantes: h.personas.map((p): Integrante => ({
    id: p.id, nombre: p.nombre, edad: p.edad === null ? "" : String(p.edad), parentesco: p.parentesco ?? "", telefono: p.telefono ?? "",
    enfermo: p.enfermo, pide_oracion: p.pide_oracion, peticion: p.peticion ?? "", entrego_vida: p.entrego_vida, estado_seguimiento: p.estado_seguimiento,
    colegio: p.colegio ?? "", grado: p.grado ?? "", salud: p.salud ?? "", talla: p.talla ?? "", escuela_dominical: p.escuela_dominical,
  })),
});

export default function DetalleHogar() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const perfil = usePerfil();
  const [h, setH] = useState<Hogar | null>(null);
  const [visitas, setVisitas] = useState<Visita[]>([]);
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [cargado, setCargado] = useState(false);
  const [falloCarga, setFalloCarga] = useState(false);
  // El hogar que se corrige, aparte del que se muestra: una recarga que falle o no lo traiga no cierra el formulario.
  const [editando, setEditando] = useState<Hogar | null>(null);
  const [mensaje, setMensaje] = useState("");
  const [registrando, setRegistrando] = useState(false);
  const [nueva, setNueva] = useState({ fecha: hoyColombia(), notas: "", lat: null as number | null, lon: null as number | null });
  const gps = useGps();

  // Solo se aplica la última respuesta: una carga anterior puede llegar después.
  const turno = useRef(0);
  const cargar = useCallback(async () => {
    const mio = ++turno.current;
    const db = crearClienteNavegador();
    const [r, v, z] = await Promise.all([
      db.from("hogares").select("*,editable,personas(id,nombre,edad,parentesco,telefono,enfermo,pide_oracion,peticion,entrego_vida,estado_seguimiento,creado_en,colegio,grado,salud,talla,escuela_dominical)")
        .eq("id", id).order("creado_en", { referencedTable: "personas" }).maybeSingle(),
      db.from("visitas").select("id,fecha,notas,lat,lon").eq("hogar_id", id).order("fecha", { ascending: false }),
      db.from("zonas").select("*").order("numero"),
    ]);
    if (mio !== turno.current) return;
    const mal = cargaFallida(r, v, z);
    setFalloCarga(mal);
    setCargado(true);
    // Si falló, se queda lo que haya en pantalla.
    if (mal) return;
    setH(r.data as Hogar | null);
    setVisitas((v.data ?? []) as Visita[]);
    setZonas((z.data ?? []) as Zona[]);
  }, [id]);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- carga inicial
    void cargar();
  }, [cargar]);
  useTiempoReal("visitas", cargar);

  const zona = useMemo(() => zonas.find((z) => z.id === h?.zona_id), [zonas, h]);
  const soloZona = useMemo(() => (zona ? [zona] : []), [zona]);
  const marcador = useMemo(() => (h?.lat != null && h?.lon != null ? { lat: h.lat, lon: h.lon } : null), [h]);

  // Suelta lo que había antes de cargar: así «Corregir» no vuelve a empezar de los datos viejos.
  const recargar = () => { setH(null); setCargado(false); void cargar(); };

  if (editando) {
    return (
      <div className="pila">
        <div className="cabecera"><h1><Pencil size={26} /><span>Corregir hogar</span></h1>
          <button className="boton fantasma" onClick={() => salir(() => setEditando(null))}>Cancelar</button></div>
        <FormularioHogar inicial={aDatos(editando)} alGuardar={() => { setEditando(null); recargar(); }} />
      </div>
    );
  }

  if (!cargado) return <p className="tenue">Cargando...</p>;
  if (!h) return falloCarga ? <FalloCarga alReintentar={recargar} /> : <p className="aviso">Este hogar no existe o no tiene permiso para verlo.</p>;

  async function registrarVisita(e: FormEvent) {
    e.preventDefault();
    if (!nueva.fecha || nueva.fecha > hoyColombia()) { setMensaje("Elija una fecha que no sea futura."); return; }
    setRegistrando(true);
    setMensaje("");
    const enLinea = navigator.onLine;
    // zona_id lo asigna la base de datos a partir del hogar.
    const { error, status } = await conLimite((corte) => crearClienteNavegador().from("visitas")
      .insert({ hogar_id: id, zona_id: h!.zona_id, fecha: nueva.fecha, notas: nueva.notas.trim() || null, lat: nueva.lat, lon: nueva.lon }).abortSignal(corte));
    setRegistrando(false);
    if (error) { setMensaje(falloAlGuardar(status, { nuevo: true, enLinea }, "No se pudo registrar la visita. Intente de nuevo.")); return; }
    setMensaje("Visita registrada.");
    setNueva({ fecha: hoyColombia(), notas: "", lat: null, lon: null });
    void cargar();
  }

  async function eliminar() {
    if (!window.confirm("¿Eliminar este hogar con sus integrantes y visitas? Esta acción no se puede deshacer.")) return;
    const { error } = await crearClienteNavegador().from("hogares").delete().eq("id", id);
    if (error) { setMensaje("No se pudo eliminar el hogar."); return; }
    router.push("/bis");
  }

  const datos: [string, string][] = [
    ["Zona", zona?.nombre ?? ""], ["Dirección", h.direccion], ["Teléfono", h.telefono ?? "-"], ["Recibió la visita", h.atendio ?? "-"],
    ["Calamidad o necesidad", h.calamidad ?? "-"], ["Petición del hogar", h.pide_oracion ? h.peticion ?? "Sí" : "No"],
    ["Seguimiento", ETIQUETA_ESTADO[h.estado_seguimiento]], ["Autorización para menores", h.autorizacion_menores ? "Sí" : "No"],
    ["Notas", h.notas ?? "-"], ["Registrado", fechaColombia(h.creado_en)],
  ];

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><Home size={28} /><span>{h.familia}</span></h1>
          <p className="tenue">{h.personas.length} integrantes · {zona?.nombre}</p>
        </div>
        <div className="fila">
          <Link href="/bis" className="boton fantasma"><ArrowLeft size={16} /><span>Volver</span></Link>
          {h.editable && <button className="boton" onClick={() => setEditando(h)}><Pencil size={16} /><span>Corregir</span></button>}
          {perfil.rol === "administrador" && <button className="boton peligro" onClick={() => void eliminar()}><Trash2 size={16} /><span>Eliminar</span></button>}
        </div>
      </div>

      <div className="detalle-rejilla">
        <div className="tabla-envoltura">
          <table><tbody>{datos.map(([e, v]) => <tr key={e}><th scope="row">{e}</th><td>{v}</td></tr>)}</tbody></table>
        </div>
        {marcador ? <MapaPuntosDinamico zonas={soloZona} marcador={marcador} casa={h.casa} /> : <div className="tarjeta vacio"><b>Sin ubicación</b><p className="tenue">Corrija el hogar para marcarlo en el mapa.</p></div>}
      </div>

      <section className="pila" style={{ gap: 10 }}>
        <h2><Users size={20} /><span>Integrantes ({h.personas.length})</span></h2>
        <div className="tabla-envoltura">
          <table>
            <thead><tr><th>Nombre</th><th>Parentesco</th><th className="numero">Edad</th><th>Situación</th><th>Seguimiento</th></tr></thead>
            <tbody>
              {h.personas.map((p) => (
                <tr key={p.id}>
                  <td>{p.edad !== null && p.edad < 18
                    ? <Link href={`/bis/ninos/${p.id}`} className="quien"><Avatar nombre={p.nombre} /><span><b>{p.nombre}</b><small>Ver ficha del niño</small></span></Link>
                    : <span className="quien"><Avatar nombre={p.nombre} /><span><b>{p.nombre}</b><small>{p.telefono ?? (p.peticion ? `Petición: ${p.peticion}` : "")}</small></span></span>}</td>
                  <td>{p.parentesco ?? "-"}</td>
                  <td className="numero">{p.edad ?? "-"}</td>
                  <td><Etiquetas fila={p} /></td>
                  <td><span className="badge badge-tenue">{ETIQUETA_ESTADO[p.estado_seguimiento]}</span></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      <section className="tarjeta pila">
        <h2><CalendarPlus size={20} /><span>Visitas ({visitas.length})</span></h2>
        {visitas.length === 0 ? <p className="tenue">Todavía no hay visitas de seguimiento registradas.</p> : (
          <ol className="linea-tiempo">
            {visitas.map((v) => <li key={v.id}><b>{v.fecha}</b><span>{v.notas ?? "Sin notas"}{v.lat !== null ? " · con ubicación" : ""}</span></li>)}
          </ol>
        )}
        <form className="pila" onSubmit={registrarVisita} style={{ gap: 10 }} inert={registrando}>
          <div className="rejilla-campos">
            <label className="campo"><span>Fecha de la visita</span><input type="date" value={nueva.fecha} onChange={(e) => setNueva({ ...nueva, fecha: e.target.value })} /></label>
            <label className="campo"><span>Notas</span><input value={nueva.notas} placeholder="Cómo encontró a la familia, qué se hizo" onChange={(e) => setNueva({ ...nueva, notas: e.target.value })} /></label>
          </div>
          <div className="fila">
            <button type="button" className="boton secundario" disabled={gps.buscando} onClick={() => gps.pedir((g) => setNueva((n) => ({ ...n, lat: g.lat, lon: g.lon })))}>
              <Crosshair size={16} /><span>{nueva.lat !== null ? "Ubicación tomada" : gps.buscando ? "Buscando..." : "Agregar mi ubicación"}</span>
            </button>
            <button className="boton secundario" disabled={registrando}><CalendarPlus size={16} /><span>{registrando ? "Registrando..." : "Registrar visita"}</span></button>
          </div>
          {gps.error && <span className="error">{gps.error}</span>}
        </form>
      </section>
      {mensaje && <p className="aviso" role="status">{mensaje}</p>}
    </div>
  );
}
