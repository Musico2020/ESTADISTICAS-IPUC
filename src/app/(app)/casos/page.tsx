"use client";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { AlertTriangle, HeartPulse } from "lucide-react";
import { Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoAccion, AvisoTope, Buscador, type Columna } from "@/components/ui/TablaDatos";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import { ETIQUETA_CASO, type TipoCaso, type Zona } from "@/lib/tipos";

type Caso = {
  id: string;
  reporte_id: string;
  tipo: TipoCaso;
  descripcion: string;
  estado: "pendiente" | "atendido";
  zonas: { nombre: string } | null;
  reportes: { fecha_jornada: string } | null;
};

export default function PaginaCasos() {
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [zona, setZona] = useState("");
  const [tipo, setTipo] = useState("");
  const [estado, setEstado] = useState("pendiente");
  const [casos, setCasos] = useState<Caso[]>([]);
  const [cargado, setCargado] = useState(false);
  const [busqueda, setBusqueda] = useState("");
  const [cambiando, setCambiando] = useState<string[]>([]);
  const enCurso = useRef(new Set<string>());
  const [error, setError] = useState("");
  const [errorAccion, setErrorAccion] = useState("");

  // Solo se aplica la última respuesta: una carga anterior puede llegar después.
  const turno = useRef(0);
  const cargar = useCallback(async () => {
    const mio = ++turno.current;
    let c = crearClienteNavegador()
      .from("casos_especiales")
      .select("id,reporte_id,tipo,descripcion,estado,zonas(nombre),reportes(fecha_jornada)")
      // El caso no tiene fecha propia: los más recientes son los de las últimas jornadas.
      .order("reportes(fecha_jornada)", { ascending: false })
      .order("id", { ascending: false })
      .limit(TOPE);

    if (zona) c = c.eq("zona_id", zona);
    if (tipo) c = c.eq("tipo", tipo);
    if (estado) c = c.eq("estado", estado);

    const { data, error: fallo } = await c;
    if (mio !== turno.current) return;
    setCargado(true);
    setError(fallo ? "No se pudieron cargar los casos." : "");
    setCasos((data ?? []) as unknown as Caso[]);
  }, [zona, tipo, estado]);

  useEffect(() => {
    void crearClienteNavegador()
      .from("zonas")
      .select("*")
      .order("numero")
      .then(({ data }) => setZonas((data ?? []) as Zona[]));
  }, []);

  useEffect(() => {
    void cargar();
  }, [cargar]);

  // La acción recarga con los filtros de ese momento, no con los que había al tocar el botón.
  const cargarActual = useRef(cargar);
  useEffect(() => { cargarActual.current = cargar; }, [cargar]);

  // El botón queda deshabilitado hasta que la lista se vuelve a cargar; la referencia frena además dos toques seguidos.
  const cambiar = useCallback(async (c: Caso) => {
    if (enCurso.current.has(c.id)) return;
    enCurso.current.add(c.id);
    setCambiando((l) => [...l, c.id]);
    const atendido = c.estado === "pendiente";
    setErrorAccion("");
    const { data, error: fallo } = await crearClienteNavegador()
      .from("casos_especiales")
      .update({
        estado: atendido ? "atendido" : "pendiente",
        atendido_en: atendido ? new Date().toISOString() : null,
      })
      .eq("id", c.id)
      .select("id");
    if (fallo) setErrorAccion("No se pudo actualizar el estado del caso.");
    else {
      // Sin error y sin filas: las políticas de la base no dejaron cambiarlo.
      if (!data?.length) setErrorAccion("No tiene permiso para cambiar este caso.");
      await cargarActual.current();
    }
    enCurso.current.delete(c.id);
    setCambiando((l) => l.filter((x) => x !== c.id));
  }, []);

  const visibles = useMemo(() => filtrarFilas(casos, busqueda, (c) => `${c.descripcion} ${ETIQUETA_CASO[c.tipo]} ${c.zonas?.nombre ?? ""}`), [casos, busqueda]);
  const columnas = useMemo<Columna<Caso>[]>(() => [
    { titulo: "Jornada", celda: (c) => <Link className="enlace-celda" href={`/reportes/${c.reporte_id}`} style={{ whiteSpace: "nowrap" }}>{c.reportes?.fecha_jornada ?? "Ver"}</Link>, orden: (c) => c.reportes?.fecha_jornada ?? null },
    { titulo: "Tipo", celda: (c) => ETIQUETA_CASO[c.tipo] ?? c.tipo, orden: (c) => ETIQUETA_CASO[c.tipo] },
    { titulo: "Zona", celda: (c) => <span className="zona-etiqueta">{c.zonas?.nombre ?? "Sin zona"}</span>, orden: (c) => c.zonas?.nombre ?? null },
    { titulo: "Descripción", celda: (c) => c.descripcion },
    { titulo: "Estado", celda: (c) => <span className={`badge ${c.estado === "pendiente" ? "badge-aviso" : "badge-exito"}`}>{c.estado === "pendiente" ? "Pendiente" : "Atendido"}</span>, orden: (c) => c.estado },
    { titulo: "Acción", celda: (c) => <button type="button" className="boton secundario" disabled={cambiando.includes(c.id)} onClick={() => void cambiar(c)}>{c.estado === "pendiente" ? "Marcar atendido" : "Reabrir"}</button> },
  ], [cambiando, cambiar]);

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><HeartPulse size={28} /><span>Casos especiales</span></h1>
          <p className="tenue">Personas enfermas, sordas o con necesidad de visitación detectadas en las jornadas</p>
        </div>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar en los casos" />
        <label className="campo"><span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <label className="campo"><span>Tipo de caso</span>
          <select value={tipo} onChange={(e) => setTipo(e.target.value)}>
            <option value="">Todos los tipos</option>
            {Object.entries(ETIQUETA_CASO).map(([v, t]) => <option key={v} value={v}>{t}</option>)}
          </select>
        </label>
        <label className="campo"><span>Estado</span>
          <select value={estado} onChange={(e) => setEstado(e.target.value)}>
            <option value="">Todos los estados</option>
            <option value="pendiente">Solo pendientes</option>
            <option value="atendido">Solo atendidos</option>
          </select>
        </label>
      </div>

      {error && <p className="aviso aviso-peligro" role="alert"><AlertTriangle size={18} /><span>{error}</span></p>}
      {casos.length >= TOPE && <AvisoTope que="casos" />}
      <AvisoAccion texto={errorAccion} />

      <TablaDatos nombre="Casos especiales" columnas={columnas} filas={visibles} inicial={{ titulo: "Jornada", descendente: true }}
        reinicio={[busqueda, zona, tipo, estado].join("|")}
        vacio={cargado && !error && <Vacio icono={<HeartPulse size={26} />}
          titulo={casos.length ? "Ningún caso coincide con la búsqueda" : estado === "pendiente" ? "No hay casos pendientes" : "No hay casos con estos filtros"}
          texto={casos.length ? "Pruebe con menos palabras." : undefined} />} />
    </div>
  );
}
