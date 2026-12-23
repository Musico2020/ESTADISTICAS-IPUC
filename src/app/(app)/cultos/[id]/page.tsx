"use client";
import type { Polygon } from "geojson";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import { Home, Pencil, Trash2 } from "lucide-react";
import { usePerfil } from "@/components/ContextoPerfil";
import { salir } from "@/components/ui/Salida";
import FormularioCulto from "@/components/FormularioCulto";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import { FalloCarga } from "@/components/ui/Datos";
import { DIAS, formatoPesos, type DatosCulto } from "@/lib/culto/validar";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { cargaFallida } from "@/lib/territorio";
import type { Zona } from "@/lib/tipos";

type Asistente = { tipo: "hermano" | "amigo"; nombre: string; telefono: string | null };
type Culto = {
  id: string; zona_id: string; creado_por: string; fecha: string; dia_semana: number; direccion: string; dueno_casa: string | null; lat: number; lon: number;
  precision_m: number | null; hermanos: number; amigos: number; ninos: number; hermanos_sin_nombre: number; amigos_sin_nombre: number; ofrenda: number;
  hubo_enfermos: boolean; se_oro_enfermos: boolean; observaciones: string | null; editable: boolean; culto_asistentes: Asistente[];
};

const aDatos = (c: Culto): DatosCulto => ({
  zona_id: c.zona_id, fecha: c.fecha, direccion: c.direccion, dueno_casa: c.dueno_casa ?? "", lat: c.lat, lon: c.lon, precision_m: c.precision_m,
  hermanos_sin_nombre: String(c.hermanos_sin_nombre), amigos_sin_nombre: String(c.amigos_sin_nombre), ninos: String(c.ninos), ofrenda: String(c.ofrenda),
  hubo_enfermos: c.hubo_enfermos, se_oro_enfermos: c.se_oro_enfermos, observaciones: c.observaciones ?? "",
});

export default function DetalleCulto() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const perfil = usePerfil();
  const [c, setC] = useState<Culto | null>(null);
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [cargado, setCargado] = useState(false);
  const [falloCarga, setFalloCarga] = useState(false);
  const [editando, setEditando] = useState(false);
  const [error, setError] = useState("");

  const cargar = useCallback(async () => {
    const db = crearClienteNavegador();
    const [r, z] = await Promise.all([db.from("cultos").select("*,editable,culto_asistentes(tipo,nombre,telefono)").eq("id", id).maybeSingle(), db.from("zonas").select("*").order("numero")]);
    const mal = cargaFallida(r, z);
    setFalloCarga(mal);
    setCargado(true);
    if (mal) return;
    setC(r.data as Culto | null);
    setZonas((z.data ?? []) as Zona[]);
  }, [id]);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- carga inicial
    void cargar();
  }, [cargar]);

  const zona = useMemo(() => zonas.find((z) => z.id === c?.zona_id), [zonas, c]);
  const marcador = useMemo(() => (c ? { lat: c.lat, lon: c.lon } : null), [c]);
  const soloZona = useMemo(() => (zona ? [zona] : []), [zona]);

  // Suelta lo que había antes de cargar: así «Corregir» no vuelve a empezar de los datos viejos.
  const recargar = () => { setC(null); setCargado(false); void cargar(); };

  if (!cargado) return <p className="tenue">Cargando...</p>;
  if (!c) return falloCarga ? <FalloCarga alReintentar={recargar} /> : <p className="aviso">Este culto no existe o no tiene permiso para verlo.</p>;

  const lista = [...c.culto_asistentes].sort((a, b) => a.nombre.localeCompare(b.nombre, "es"));
  const conNombre = { hermanos: lista.filter((a) => a.tipo === "hermano").length, amigos: lista.filter((a) => a.tipo === "amigo").length };

  async function eliminar() {
    if (!window.confirm("¿Eliminar este culto? Esta acción no se puede deshacer.")) return;
    const { error: fallo } = await crearClienteNavegador().from("cultos").delete().eq("id", id);
    if (fallo) { setError("No se pudo eliminar el culto."); return; }
    router.push("/cultos");
  }

  if (editando) {
    return (
      <div className="pila">
        <div className="cabecera"><h1><Pencil size={26} /><span>Corregir culto</span></h1>
          <button className="boton fantasma" onClick={() => salir(() => setEditando(false))}>Cancelar</button></div>
        <FormularioCulto inicial={aDatos(c)} cultoId={c.id} conNombre={conNombre} alGuardar={() => { setEditando(false); recargar(); }} />
      </div>
    );
  }

  const filas: [string, string | number][] = [
    ["Fecha", `${DIAS[c.dia_semana]} ${c.fecha}`], ["Zona", zona?.nombre ?? ""], ["Dueño de la casa", c.dueno_casa ?? "-"], ["Dirección", c.direccion],
    ["Hermanos", `${c.hermanos} (${conNombre.hermanos} con nombre, ${c.hermanos_sin_nombre} sin nombre)`],
    ["Amigos", `${c.amigos} (${conNombre.amigos} con nombre, ${c.amigos_sin_nombre} sin nombre)`],
    ["Niños", c.ninos], ["Ofrenda", formatoPesos(c.ofrenda)],
    ["Enfermos", c.hubo_enfermos ? (c.se_oro_enfermos ? "Sí, se oró por ellos" : "Sí") : "No"],
    ["Ubicación", `${c.lat.toFixed(6)}, ${c.lon.toFixed(6)}${c.precision_m ? ` (±${c.precision_m} m)` : ""}`],
    ["Observaciones", c.observaciones ?? "-"],
  ];

  return (
    <div className="pila">
      <h1><Home size={28} style={{ color: "var(--marca)" }} /><span>Culto del {DIAS[c.dia_semana].toLowerCase()} {c.fecha}</span></h1>
      <MapaPuntosDinamico zonas={soloZona} marcador={marcador} casa={(c as { casa?: Polygon | null }).casa} />
      <div className="tarjeta tabla-envoltura">
        <table><tbody>{filas.map(([e, v]) => <tr key={e}><th scope="row">{e}</th><td>{v}</td></tr>)}</tbody></table>
      </div>
      {lista.length > 0 && (
        <div className="tarjeta tabla-envoltura">
          <table>
            <thead><tr><th>Asistente</th><th>Tipo</th><th>Teléfono</th></tr></thead>
            <tbody>
              {lista.map((a, n) => (
                <tr key={n}><td>{a.nombre}</td><td>{a.tipo === "hermano" ? "Hermano" : "Amigo"}</td><td>{a.telefono ?? "-"}</td></tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {error && <p className="aviso" role="alert">{error}</p>}
      <div className="fila">
        {c.editable && <button className="boton" onClick={() => setEditando(true)}><Pencil size={16} /><span>Corregir</span></button>}
        {perfil.rol === "administrador" && <button className="boton peligro" onClick={() => void eliminar()}><Trash2 size={16} /><span>Eliminar</span></button>}
        <Link href={`/amigos/nuevo?culto=${c.id}`} className="boton secundario">Registrar amigo de este culto</Link>
        <Link href={`/bis/nuevo?culto=${c.id}`} className="boton secundario">Registrar hogar de este culto</Link>
        <Link href="/cultos" className="boton secundario">Volver a cultos</Link>
      </div>
    </div>
  );
}
