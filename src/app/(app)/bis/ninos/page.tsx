"use client";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useState } from "react";
import { Baby, Search, Radio, AlertTriangle, School, HeartPulse, Church, Home } from "lucide-react";
import { Avatar, Etiquetas, Indicador, Vacio } from "@/components/ui/Datos";
import { ETIQUETA_ESTADO, type EstadoSeguimiento } from "@/lib/persona/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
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

  useEffect(() => {
    void crearClienteNavegador().from("zonas").select("*").order("numero").then(({ data }) => setZonas((data ?? []) as Zona[]));
  }, []);

  const cargar = useCallback(async () => {
    let c = crearClienteNavegador().from("personas")
      .select("id,zona_id,nombre,edad,parentesco,colegio,grado,salud,talla,escuela_dominical,enfermo,pide_oracion,entrego_vida,estado_seguimiento,hogares(id,familia,direccion,calamidad)")
      .eq("tipo", "integrante").lt("edad", 18).order("nombre").limit(1000);
    if (zona) c = c.eq("zona_id", zona);
    if (rango) { const [a, b] = rango.split("-").map(Number); c = c.gte("edad", a).lte("edad", b); }
    if (busqueda.trim()) c = c.ilike("nombre", `%${busqueda.trim()}%`);
    const { data, error: fallo } = await c;
    setError(!!fallo);
    setNinos((data ?? []) as unknown as Nino[]);
  }, [zona, rango, busqueda]);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- carga al entrar y al cambiar los filtros
    void cargar();
  }, [cargar]);
  const enVivo = useTiempoReal("personas", cargar);
  const nombreZona = useCallback((id: string) => zonas.find((z) => z.id === id)?.nombre ?? "", [zonas]);
  const estudian = useMemo(() => ninos.filter((n) => n.colegio).length, [ninos]);

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><Baby size={28} /><span>BIS niños</span></h1>
          <p className="tenue">Los niños y jóvenes de los hogares visitados. Se registran dentro de su hogar.</p>
        </div>
        <Link href="/bis/nuevo" className="boton"><Home size={18} /><span>Registrar hogar</span></Link>
      </div>

      <div className="tarjeta filtros">
        <label className="campo" style={{ flex: "1 1 220px" }}>
          <span><Search size={14} /> Buscar por nombre</span>
          <input value={busqueda} onChange={(e) => setBusqueda(e.target.value)} placeholder="Escriba un nombre" />
        </label>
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

      <div className="rejilla-kpi">
        <Indicador seccion="vis" icono={<Baby size={18} />} valor={ninos.length} texto="Niños y jóvenes" />
        <Indicador seccion="evangelismo" icono={<School size={18} />} valor={estudian} texto="Con colegio registrado" />
        <Indicador seccion="cultos" icono={<Church size={18} />} valor={ninos.filter((n) => n.escuela_dominical).length} texto="En escuela dominical" />
        <Indicador seccion="casos" icono={<HeartPulse size={18} />} valor={ninos.filter((n) => n.enfermo || n.salud).length} texto="Con salud o necesidad especial" />
      </div>

      {ninos.length === 0 ? (
        <Vacio icono={<Baby size={26} />} titulo="No hay niños con estos filtros" texto="Los niños aparecen aquí al registrarlos como integrantes de un hogar BIS." />
      ) : (
        <div className="tabla-envoltura">
          <table>
            <thead><tr><th>Niño</th><th className="numero">Edad</th><th>Hogar</th><th>Colegio</th><th>Situación</th><th>Seguimiento</th></tr></thead>
            <tbody>
              {ninos.map((n) => (
                <tr key={n.id}>
                  <td><Link href={`/bis/ninos/${n.id}`} className="quien"><Avatar nombre={n.nombre} /><span><b>{n.nombre}</b><small>{n.parentesco ?? ""} · {nombreZona(n.zona_id)}</small></span></Link></td>
                  <td className="numero">{n.edad}</td>
                  <td>{n.hogares ? <Link href={`/bis/${n.hogares.id}`}>{n.hogares.familia}</Link> : "-"}</td>
                  <td>{n.colegio ? `${n.colegio}${n.grado ? ` · ${n.grado}` : ""}` : <span className="tenue">-</span>}</td>
                  <td><Etiquetas fila={n} /></td>
                  <td><span className="badge badge-tenue">{ETIQUETA_ESTADO[n.estado_seguimiento]}</span></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
