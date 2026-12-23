"use client";
import type { Polygon } from "geojson";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { Users, PlusCircle, Radio, AlertTriangle, HeartPulse, HandHeart, Home, Baby } from "lucide-react";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import type { Punto } from "@/components/MapaPuntos";
import { Avatar, Indicador, Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoTope, Buscador, columnaZona, type Columna } from "@/components/ui/TablaDatos";
import { COLOR_CAPA } from "@/lib/mapa/capas";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { escaparHtml } from "@/lib/texto";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import { useTiempoReal } from "@/lib/tiempoReal";
import type { Sector, Zona } from "@/lib/tipos";

type Miembro = { edad: number | null; enfermo: boolean; pide_oracion: boolean };
type Fila = {
  id: string; zona_id: string; familia: string; direccion: string; lat: number | null; lon: number | null; calamidad: string | null;
  pide_oracion: boolean; estado_seguimiento: EstadoSeguimiento; creado_en: string; personas: Miembro[]; casa: Polygon | null;
};

export default function ListaHogares() {
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [sectores, setSectores] = useState<Sector[]>([]);
  const [filas, setFilas] = useState<Fila[]>([]);
  const [zona, setZona] = useState("");
  const [busqueda, setBusqueda] = useState("");
  const [error, setError] = useState(false);
  const [cargado, setCargado] = useState(false);

  useEffect(() => {
    const db = crearClienteNavegador();
    void Promise.all([db.from("zonas").select("*").order("numero"), db.from("sectores").select("*").order("numero")]).then(([z, s]) => {
      setZonas((z.data ?? []) as Zona[]);
      setSectores((s.data ?? []) as Sector[]);
    });
  }, []);

  // Solo se aplica la última respuesta: una carga anterior puede llegar después.
  const turno = useRef(0);
  const cargar = useCallback(async () => {
    const mio = ++turno.current;
    let c = crearClienteNavegador().from("hogares")
      .select("id,zona_id,familia,direccion,lat,lon,casa,calamidad,pide_oracion,estado_seguimiento,creado_en,personas(edad,enfermo,pide_oracion)")
      .order("creado_en", { ascending: false }).limit(TOPE);
    if (zona) c = c.eq("zona_id", zona);
    const { data, error: fallo } = await c;
    if (mio !== turno.current) return;
    setError(!!fallo);
    setFilas((data ?? []) as Fila[]);
    setCargado(true);
  }, [zona]);

  useEffect(() => {
    void cargar();
  }, [cargar]);

  const enVivo = useTiempoReal("hogares", cargar);
  useTiempoReal("personas", cargar);
  const nombreZona = useCallback((id: string) => zonas.find((z) => z.id === id)?.nombre ?? "", [zonas]);
  const visibles = useMemo(() => filtrarFilas(filas, busqueda, (f) => `${f.familia} ${f.direccion}`), [filas, busqueda]);
  const columnas = useMemo<Columna<Fila>[]>(() => [
    { titulo: "Familia", celda: (f) => <Link href={`/bis/${f.id}`} className="quien"><Avatar nombre={f.familia} /><span><b>{f.familia}</b><small>{f.direccion}</small></span></Link>, orden: (f) => f.familia },
    columnaZona<Fila>((f) => nombreZona(f.zona_id)),
    { titulo: "Integrantes", numero: true, celda: (f) => f.personas.length, orden: (f) => f.personas.length, total: (l) => l.reduce((a, f) => a + f.personas.length, 0) },
    { titulo: "Necesidad", celda: (f) => f.calamidad, orden: (f) => f.calamidad },
    { titulo: "Seguimiento", celda: (f) => <span className="badge badge-tenue">{ETIQUETA_ESTADO[f.estado_seguimiento]}</span>, orden: (f) => ETIQUETA_ESTADO[f.estado_seguimiento] },
  ], [nombreZona]);
  const puntos: Punto[] = useMemo(() => visibles.filter((f) => f.lat !== null && f.lon !== null).map((f) => ({
    id: f.id, lat: f.lat!, lon: f.lon!, casa: f.casa, color: COLOR_CAPA.vis,
    ventana: `<b>${escaparHtml(f.familia)}</b> · ${f.personas.length} ${f.personas.length === 1 ? "integrante" : "integrantes"}<br>${escaparHtml(f.direccion)}<br>${escaparHtml(nombreZona(f.zona_id))}<br><a href="/bis/${f.id}">Ver hogar</a>`,
  })), [visibles, nombreZona]);
  const miembros = visibles.flatMap((f) => f.personas);
  const ninos = miembros.filter((m) => m.edad !== null && m.edad < 18).length;
  const enfermos = miembros.filter((m) => m.enfermo).length;
  const oracion = visibles.filter((f) => f.pide_oracion || f.personas.some((m) => m.pide_oracion)).length;

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><Users size={28} /><span>BIS: hogares visitados</span></h1>
          <p className="tenue">Cada hogar con su familia completa, sus necesidades y las visitas</p>
        </div>
        <Link href="/bis/nuevo" className="boton"><PlusCircle size={18} /><span>Registrar hogar</span></Link>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por familia o dirección" />
        <label className="campo">
          <span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <span className={`badge ${enVivo ? "badge-exito" : "badge-tenue"}`}><Radio size={13} /> {enVivo ? "En vivo" : "Conectando..."}</span>
      </div>

      {error && <p className="aviso" role="alert"><AlertTriangle size={18} /><span>No se pudieron cargar los hogares.</span></p>}

      {filas.length >= TOPE && <AvisoTope que="hogares" />}

      <div className="rejilla-kpi">
        <Indicador seccion="vis" icono={<Home size={18} />} valor={visibles.length} texto={visibles.length === 1 ? "Hogar" : "Hogares"} />
        <Indicador seccion="evangelismo" icono={<Users size={18} />} valor={miembros.length} texto={miembros.length === 1 ? "Persona" : "Personas"} />
        <Indicador seccion="amigos" icono={<Baby size={18} />} valor={ninos} texto={ninos === 1 ? "Niño o joven" : "Niños y jóvenes"} />
        <Indicador seccion="casos" icono={<HeartPulse size={18} />} valor={enfermos} texto={enfermos === 1 ? "Enfermo" : "Enfermos"} />
        <Indicador seccion="informes" icono={<HandHeart size={18} />} valor={oracion} texto={oracion === 1 ? "Hogar que pide oración" : "Hogares que piden oración"} />
      </div>

      <MapaPuntosDinamico zonas={zonas} sectores={sectores} puntos={puntos} />

      <TablaDatos nombre="Hogares BIS" columnas={columnas} filas={visibles} reinicio={[busqueda, zona].join("|")}
        vacio={cargado && !error && <Vacio icono={<Home size={26} />}
          titulo={filas.length ? "Ningún hogar coincide con la búsqueda" : zona ? "No hay hogares en esta zona" : "Todavía no hay hogares visitados"}
          texto={filas.length ? "Pruebe con menos palabras." : "Registre la primera visita con el botón de arriba."} />} />
    </div>
  );
}
