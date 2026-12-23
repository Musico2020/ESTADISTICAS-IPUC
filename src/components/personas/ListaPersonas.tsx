"use client";
import type { Polygon } from "geojson";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { HeartHandshake, PlusCircle, Radio, AlertTriangle, HeartPulse, HandHeart, Sparkles, Users } from "lucide-react";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import type { Punto } from "@/components/MapaPuntos";
import { Avatar, Etiquetas, Indicador, Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoTope, Buscador, columnaZona, type Columna } from "@/components/ui/TablaDatos";
import { COLOR_CAPA } from "@/lib/mapa/capas";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { escaparHtml } from "@/lib/texto";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import { useTiempoReal } from "@/lib/tiempoReal";
import type { Sector, Zona } from "@/lib/tipos";

type Fila = {
  id: string; zona_id: string; nombre: string; edad: number | null; lat: number | null; lon: number | null; telefono: string | null;
  enfermo: boolean; pide_oracion: boolean; entrego_vida: boolean; estado_seguimiento: EstadoSeguimiento; casa: Polygon | null;
};

export default function ListaPersonas() {
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [sectores, setSectores] = useState<Sector[]>([]);
  const [filas, setFilas] = useState<Fila[]>([]);
  const [zona, setZona] = useState("");
  const [busqueda, setBusqueda] = useState("");
  const [filtro, setFiltro] = useState<"" | "enfermo" | "pide_oracion" | "entrego_vida">("");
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
    let c = crearClienteNavegador().from("personas")
      .select("id,zona_id,nombre,edad,lat,lon,casa,telefono,enfermo,pide_oracion,entrego_vida,estado_seguimiento")
      .eq("tipo", "amigo").order("creado_en", { ascending: false }).limit(TOPE);
    if (zona) c = c.eq("zona_id", zona);
    if (filtro) c = c.eq(filtro, true);
    const { data, error: fallo } = await c;
    if (mio !== turno.current) return;
    setError(!!fallo);
    setFilas((data ?? []) as Fila[]);
    setCargado(true);
  }, [zona, filtro]);

  useEffect(() => {
    void cargar();
  }, [cargar]);

  const enVivo = useTiempoReal("personas", cargar);
  const nombreZona = useCallback((id: string) => zonas.find((z) => z.id === id)?.nombre ?? "", [zonas]);
  const visibles = useMemo(() => filtrarFilas(filas, busqueda, (f) => `${f.nombre} ${f.telefono ?? ""}`, (f) => f.telefono), [filas, busqueda]);
  const columnas = useMemo<Columna<Fila>[]>(() => [
    { titulo: "Nombre", celda: (f) => <Link href={`/amigos/${f.id}`} className="quien"><Avatar nombre={f.nombre} /><span><b>{f.nombre}</b><small>{f.telefono ?? "Sin teléfono"}</small></span></Link>, orden: (f) => f.nombre },
    { titulo: "Edad", numero: true, celda: (f) => f.edad, orden: (f) => f.edad },
    columnaZona<Fila>((f) => nombreZona(f.zona_id)),
    { titulo: "Situación", celda: (f) => <Etiquetas fila={f} /> },
    { titulo: "Seguimiento", celda: (f) => <span className="badge badge-tenue">{ETIQUETA_ESTADO[f.estado_seguimiento]}</span>, orden: (f) => ETIQUETA_ESTADO[f.estado_seguimiento] },
  ], [nombreZona]);
  const puntos: Punto[] = useMemo(() => visibles.filter((f) => f.lat !== null && f.lon !== null).map((f) => ({
    id: f.id, lat: f.lat!, lon: f.lon!, casa: f.casa, color: COLOR_CAPA.amigos,
    ventana: `<b>${escaparHtml(f.nombre)}</b>${f.edad !== null ? ` · ${f.edad} ${f.edad === 1 ? "año" : "años"}` : ""}<br>${escaparHtml(nombreZona(f.zona_id))}<br><a href="/amigos/${f.id}">Ver ficha</a>`,
  })), [visibles, nombreZona]);
  const cuenta = (c: "enfermo" | "pide_oracion" | "entrego_vida") => visibles.filter((f) => f[c]).length;

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><HeartHandshake size={28} /><span>Amigos</span></h1>
          <p className="tenue">Amigos alcanzados en cultos y evangelismo, con su seguimiento</p>
        </div>
        <Link href="/amigos/nuevo" className="boton"><PlusCircle size={18} /><span>Registrar amigo</span></Link>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por nombre o teléfono" />
        <label className="campo">
          <span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <label className="campo">
          <span>Mostrar</span>
          <select value={filtro} onChange={(e) => setFiltro(e.target.value as typeof filtro)}>
            <option value="">Todos</option>
            <option value="enfermo">Enfermos</option>
            <option value="pide_oracion">Piden oración</option>
            <option value="entrego_vida">Se entregaron a Cristo</option>
          </select>
        </label>
        <span className={`badge ${enVivo ? "badge-exito" : "badge-tenue"}`}><Radio size={13} /> {enVivo ? "En vivo" : "Conectando..."}</span>
      </div>

      {error && <p className="aviso" role="alert"><AlertTriangle size={18} /><span>No se pudieron cargar las fichas.</span></p>}

      {filas.length >= TOPE && <AvisoTope que="amigos" />}

      <div className="rejilla-kpi">
        <Indicador seccion="amigos" icono={<Users size={18} />} valor={visibles.length} texto={visibles.length === 1 ? "Amigo" : "Amigos"} />
        <Indicador seccion="casos" icono={<HeartPulse size={18} />} valor={cuenta("enfermo")} texto={cuenta("enfermo") === 1 ? "Enfermo" : "Enfermos"} />
        <Indicador seccion="informes" icono={<HandHeart size={18} />} valor={cuenta("pide_oracion")} texto={cuenta("pide_oracion") === 1 ? "Pide oración" : "Piden oración"} />
        <Indicador seccion="cultos" icono={<Sparkles size={18} />} valor={cuenta("entrego_vida")} texto={cuenta("entrego_vida") === 1 ? "Se entregó a Cristo" : "Se entregaron a Cristo"} />
      </div>

      <MapaPuntosDinamico zonas={zonas} sectores={sectores} puntos={puntos} />

      <TablaDatos nombre="Amigos" columnas={columnas} filas={visibles} reinicio={[busqueda, zona, filtro].join("|")}
        vacio={cargado && !error && <Vacio icono={<HeartHandshake size={26} />}
          titulo={filas.length ? "Ningún amigo coincide con la búsqueda" : zona || filtro ? "No hay amigos con estos filtros" : "Todavía no hay amigos"}
          texto={filas.length ? "Pruebe con menos palabras." : zona || filtro ? "Quite algún filtro." : "Registre el primero con el botón de arriba."} />} />
    </div>
  );
}
