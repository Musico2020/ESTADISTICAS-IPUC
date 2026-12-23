"use client";
import type { Polygon } from "geojson";
import { COLOR_CAPA } from "@/lib/mapa/capas";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState, type CSSProperties } from "react";
import { Home, PlusCircle, Radio, AlertTriangle } from "lucide-react";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import SelectorPeriodo, { type Periodo } from "@/components/SelectorPeriodo";
import { Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoTope, Buscador, columnaZona, type Columna } from "@/components/ui/TablaDatos";
import type { Punto } from "@/components/MapaPuntos";
import { DIAS, formatoPesos } from "@/lib/culto/validar";
import { periodoDeAnio } from "@/lib/mapa/periodo";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { escaparHtml } from "@/lib/texto";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import { useTiempoReal } from "@/lib/tiempoReal";
import type { Sector, Zona } from "@/lib/tipos";

type Culto = {
  id: string; zona_id: string; fecha: string; dia_semana: number; direccion: string; lat: number; lon: number;
  hermanos: number; amigos: number; ninos: number; ofrenda: number; hubo_enfermos: boolean; casa: Polygon | null; dueno_casa: string | null; culto_asistentes: { nombre: string }[];
};

export default function PaginaCultos() {
  const [periodo, setPeriodo] = useState<Periodo>(() => periodoDeAnio(new Date().getFullYear()));
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [sectores, setSectores] = useState<Sector[]>([]);
  const [cultos, setCultos] = useState<Culto[]>([]);
  const [cargado, setCargado] = useState(false);
  const [busqueda, setBusqueda] = useState("");
  const [zona, setZona] = useState("");
  const [error, setError] = useState(false);
  const [nuevo, setNuevo] = useState("");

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
    let c = crearClienteNavegador().from("cultos")
      .select("id,zona_id,fecha,dia_semana,direccion,dueno_casa,lat,lon,casa,hermanos,amigos,ninos,ofrenda,hubo_enfermos,culto_asistentes(nombre)")
      .gte("fecha", periodo.desde).lte("fecha", periodo.hasta).order("fecha", { ascending: false }).order("creado_en", { ascending: false }).limit(TOPE);
    if (zona) c = c.eq("zona_id", zona);
    const { data, error: fallo } = await c;
    if (mio !== turno.current) return;
    setError(!!fallo);
    setCultos((data ?? []) as Culto[]);
    setCargado(true);
  }, [periodo, zona]);

  useEffect(() => {
    void cargar();
  }, [cargar]);

  const enVivo = useTiempoReal("cultos", useCallback(() => {
    setNuevo("Se actualizaron los cultos");
    void cargar();
    setTimeout(() => setNuevo(""), 4000);
  }, [cargar]));

  const nombreZona = useCallback((id: string) => zonas.find((z) => z.id === id)?.nombre ?? "", [zonas]);
  const visibles = useMemo(() => filtrarFilas(cultos, busqueda, (c) => [c.direccion, c.dueno_casa, ...c.culto_asistentes.map((a) => a.nombre)].join(" ")), [cultos, busqueda]);
  const columnas = useMemo<Columna<Culto>[]>(() => {
    const suma = (de: (c: Culto) => number) => (f: Culto[]) => f.reduce((a, c) => a + de(c), 0);
    const personas = (c: Culto) => c.hermanos + c.amigos + c.ninos;
    const numero = (titulo: string, de: (c: Culto) => number): Columna<Culto> => ({ titulo, numero: true, celda: de, orden: de, total: suma(de) });
    return [
      { titulo: "Fecha", celda: (c) => <Link className="enlace-celda" href={`/cultos/${c.id}`}>{DIAS[c.dia_semana]} <span style={{ whiteSpace: "nowrap" }}>{c.fecha}</span></Link>, orden: (c) => c.fecha },
      { titulo: "Casa", celda: (c) => <>{c.direccion}{c.dueno_casa && <small>{c.dueno_casa}</small>}</>, orden: (c) => c.direccion },
      columnaZona<Culto>((c) => nombreZona(c.zona_id)),
      numero("Hermanos", (c) => c.hermanos), numero("Amigos", (c) => c.amigos), numero("Niños", (c) => c.ninos), numero("Total", personas),
      { titulo: "Ofrenda", numero: true, celda: (c) => formatoPesos(c.ofrenda), orden: (c) => c.ofrenda, total: (f) => formatoPesos(suma((c) => c.ofrenda)(f)) },
    ];
  }, [nombreZona]);
  const puntos: Punto[] = useMemo(() => visibles.map((c) => ({
    id: c.id, lat: c.lat, lon: c.lon, casa: c.casa, color: COLOR_CAPA.cultos,
    ventana: `<b>${escaparHtml(c.direccion)}</b><br>${DIAS[c.dia_semana]} ${c.fecha} · ${escaparHtml(nombreZona(c.zona_id))}<br>`
      + `Hermanos: ${c.hermanos} · Amigos: ${c.amigos} · Niños: ${c.ninos}<br><a href="/cultos/${c.id}">Ver detalle</a>`,
  })), [visibles, nombreZona]);

  const t = visibles.reduce((a, c) => ({ hermanos: a.hermanos + c.hermanos, amigos: a.amigos + c.amigos, ninos: a.ninos + c.ninos, ofrenda: a.ofrenda + c.ofrenda }),
    { hermanos: 0, amigos: 0, ninos: 0, ofrenda: 0 });

  return (
    <div className="pila">
      <div style={{ display: "flex", flexWrap: "wrap", alignItems: "center", justifyContent: "space-between", gap: 14 }}>
        <div>
          <h1><Home size={28} /><span>Cultos en casas</span></h1>
          <p className="tenue">Cada casa donde se hizo culto aparece en verde, en tiempo real</p>
        </div>
        <Link href="/cultos/nuevo" className="boton"><PlusCircle size={18} /><span>Registrar culto</span></Link>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por dirección, dueño o asistente" />
        <SelectorPeriodo alCambiar={setPeriodo} />
        <label className="campo" style={{ minWidth: 180 }}>
          <span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <span className={`badge ${enVivo ? "badge-exito" : "badge-tenue"}`} title="Los cultos nuevos aparecen sin recargar">
          <Radio size={13} /> {enVivo ? "En vivo" : "Conectando..."}
        </span>
      </div>

      {nuevo && <p className="aviso" role="status">{nuevo}</p>}
      {error && <p className="aviso" role="alert"><AlertTriangle size={18} /><span>No se pudieron cargar los cultos.</span></p>}
      {cultos.length >= TOPE && <AvisoTope que="cultos" />}

      <div className="rejilla-kpi">
        <Kpi valor={visibles.length} texto={visibles.length === 1 ? "Culto" : "Cultos"} />
        <Kpi valor={t.hermanos} texto={t.hermanos === 1 ? "Hermano" : "Hermanos"} />
        <Kpi valor={t.amigos} texto={t.amigos === 1 ? "Amigo" : "Amigos"} />
        <Kpi valor={t.ninos} texto={t.ninos === 1 ? "Niño" : "Niños"} />
        {/* El «$» no se separa de la cifra; si es larga, la letra se achica. */}
        <Kpi valor={formatoPesos(t.ofrenda).replace(" ", "\u00a0")} texto="Ofrenda" larga />
      </div>

      <MapaPuntosDinamico zonas={zonas} sectores={sectores} puntos={puntos} />

      <TablaDatos nombre="Cultos en casas" columnas={columnas} filas={visibles} inicial={{ titulo: "Fecha", descendente: true }}
        reinicio={[busqueda, periodo.desde, periodo.hasta, zona].join("|")}
        vacio={cargado && !error && <Vacio icono={<Home size={26} />}
          titulo={cultos.length ? "Ningún culto coincide con la búsqueda" : "No hay cultos en este período"}
          texto={cultos.length ? "Pruebe con menos palabras." : "Cambie el período o registre el primero."} />} />
    </div>
  );
}

function Kpi({ valor, texto, larga }: { valor: number | string; texto: string; larga?: boolean }) {
  return (
    <div className={larga ? "kpi kpi-larga" : "kpi"} style={larga ? { "--letras": String(valor).length } as CSSProperties : undefined}>
      <b>{valor}</b><span>{texto}</span>
    </div>
  );
}
