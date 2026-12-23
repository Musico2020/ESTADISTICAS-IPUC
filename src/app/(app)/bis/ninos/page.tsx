"use client";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { Baby, Radio, AlertTriangle, School, HeartPulse, Church, Home } from "lucide-react";
import { Avatar, Etiquetas, Indicador, Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoTope, Buscador, type Columna } from "@/components/ui/TablaDatos";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import { useTiempoReal } from "@/lib/tiempoReal";
import type { Zona } from "@/lib/tipos";

type Nino = {
  id: string; zona_id: string; nombre: string; edad: number; parentesco: string | null; colegio: string | null; grado: string | null;
  salud: string | null; talla: string | null; escuela_dominical: boolean; enfermo: boolean; pide_oracion: boolean; entrego_vida: boolean;
  estado_seguimiento: EstadoSeguimiento; hogares: { id: string; familia: string; direccion: string; calamidad: string | null } | null;
};

const RANGOS = { "": "Todas las edades", "0-5": "0 a 5 años", "6-11": "6 a 11 años", "12-17": "12 a 17 años" } as const;

// BIS niños: los menores de 18 años de los hogares visitados, con su ficha propia.
export default function NinosBis() {
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [ninos, setNinos] = useState<Nino[]>([]);
  const [zona, setZona] = useState("");
  const [rango, setRango] = useState<keyof typeof RANGOS>("");
  const [busqueda, setBusqueda] = useState("");
  const [error, setError] = useState(false);
  const [cargado, setCargado] = useState(false);

  useEffect(() => {
    void crearClienteNavegador().from("zonas").select("*").order("numero").then(({ data }) => setZonas((data ?? []) as Zona[]));
  }, []);

  // Solo se aplica la última respuesta: una carga anterior puede llegar después.
  const turno = useRef(0);
  const cargar = useCallback(async () => {
    const mio = ++turno.current;
    let c = crearClienteNavegador().from("personas")
      .select("id,zona_id,nombre,edad,parentesco,colegio,grado,salud,talla,escuela_dominical,enfermo,pide_oracion,entrego_vida,estado_seguimiento,hogares(id,familia,direccion,calamidad)")
      .eq("tipo", "integrante").lt("edad", 18).order("creado_en", { ascending: false }).limit(TOPE);
    if (zona) c = c.eq("zona_id", zona);
    if (rango) { const [a, b] = rango.split("-").map(Number); c = c.gte("edad", a).lte("edad", b); }
    const { data, error: fallo } = await c;
    if (mio !== turno.current) return;
    setError(!!fallo);
    setNinos((data ?? []) as unknown as Nino[]);
    setCargado(true);
  }, [zona, rango]);

  useEffect(() => {
    void cargar();
  }, [cargar]);
  const enVivo = useTiempoReal("personas", cargar);
  const nombreZona = useCallback((id: string) => zonas.find((z) => z.id === id)?.nombre ?? "", [zonas]);
  const visibles = useMemo(() => filtrarFilas(ninos, busqueda, (n) => `${n.nombre} ${n.hogares?.familia ?? ""} ${n.colegio ?? ""}`), [ninos, busqueda]);
  const columnas = useMemo<Columna<Nino>[]>(() => [
    { titulo: "Niño", celda: (n) => <Link href={`/bis/ninos/${n.id}`} className="quien"><Avatar nombre={n.nombre} /><span><b>{n.nombre}</b><small>{[n.parentesco, nombreZona(n.zona_id)].filter(Boolean).join(", ")}</small></span></Link>, orden: (n) => n.nombre },
    { titulo: "Edad", numero: true, celda: (n) => n.edad, orden: (n) => n.edad },
    { titulo: "Hogar", celda: (n) => (n.hogares ? <Link className="enlace-celda" href={`/bis/${n.hogares.id}`}>{n.hogares.familia}</Link> : null), orden: (n) => n.hogares?.familia ?? null },
    { titulo: "Colegio", celda: (n) => (n.colegio ? <>{n.colegio}{n.grado && <small>{n.grado}</small>}</> : null), orden: (n) => n.colegio },
    { titulo: "Situación", celda: (n) => <Etiquetas fila={n} /> },
    { titulo: "Seguimiento", celda: (n) => <span className="badge badge-tenue">{ETIQUETA_ESTADO[n.estado_seguimiento]}</span>, orden: (n) => ETIQUETA_ESTADO[n.estado_seguimiento] },
  ], [nombreZona]);
  const estudian = visibles.filter((n) => n.colegio).length;
  const dominical = visibles.filter((n) => n.escuela_dominical).length;
  const conSalud = visibles.filter((n) => n.enfermo || n.salud).length;

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><Baby size={28} /><span>BIS niños</span></h1>
          <p className="tenue">Los niños y jóvenes de los hogares visitados. Se registran dentro de su hogar.</p>
        </div>
        <Link href="/bis/nuevo" className="boton"><Home size={18} /><span>Registrar hogar</span></Link>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por nombre, familia o colegio" />
        <label className="campo">
          <span>Edad</span>
          <select value={rango} onChange={(e) => setRango(e.target.value as keyof typeof RANGOS)}>
            {Object.entries(RANGOS).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
          </select>
        </label>
        <label className="campo">
          <span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <span className={`badge ${enVivo ? "badge-exito" : "badge-tenue"}`}><Radio size={13} /> {enVivo ? "En vivo" : "Conectando..."}</span>
      </div>

      {error && <p className="aviso" role="alert"><AlertTriangle size={18} /><span>No se pudieron cargar los niños.</span></p>}

      {ninos.length >= TOPE && <AvisoTope que="niños" />}

      <div className="rejilla-kpi">
        <Indicador seccion="vis" icono={<Baby size={18} />} valor={visibles.length} texto={visibles.length === 1 ? "Niño o joven" : "Niños y jóvenes"} />
        <Indicador seccion="evangelismo" icono={<School size={18} />} valor={estudian} texto="Con colegio registrado" />
        <Indicador seccion="cultos" icono={<Church size={18} />} valor={dominical} texto="En escuela dominical" />
        <Indicador seccion="casos" icono={<HeartPulse size={18} />} valor={conSalud} texto="Con salud o necesidad especial" />
      </div>

      <TablaDatos nombre="BIS niños" columnas={columnas} filas={visibles} inicial={{ titulo: "Niño", descendente: false }}
        reinicio={[busqueda, zona, rango].join("|")}
        vacio={cargado && !error && <Vacio icono={<Baby size={26} />}
          titulo={ninos.length ? "Ningún niño coincide con la búsqueda" : zona || rango ? "No hay niños con estos filtros" : "Todavía no hay niños"}
          texto={ninos.length ? "Pruebe con menos palabras." : "Los niños aparecen aquí al registrarlos como integrantes de un hogar BIS."} />} />
    </div>
  );
}
