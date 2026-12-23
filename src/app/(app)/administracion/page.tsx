"use client";
import Link from "next/link";
import { useCallback, useEffect, useRef, useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import {
  ShieldCheck,
  UserPlus,
  Users,
  MapPin,
  UploadCloud,
  Lock,
  User,
  Layers,
  Search,
  CheckCircle2,
  AlertCircle,
} from "lucide-react";
import { usePerfil } from "@/components/ContextoPerfil";
import { Avatar, Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoAccion, Buscador, columnaZona, type Columna } from "@/components/ui/TablaDatos";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import type { Manzana, Perfil, Rol, Sector, Zona } from "@/lib/tipos";
import { ETIQUETA_ROL } from "@/lib/roles";
import { filtrarFilas } from "@/lib/tabla";

const NUEVO = { usuario: "", password: "", nombre_completo: "", rol: "lider_zona" as Rol, zona_id: "", sector_id: "" };

export default function PaginaAdministracion() {
  const perfil = usePerfil();
  const router = useRouter();
  const esAdmin = perfil.rol === "administrador";
  const [perfiles, setPerfiles] = useState<Perfil[]>([]);
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [sectores, setSectores] = useState<Sector[]>([]);
  const [nuevo, setNuevo] = useState(NUEVO);
  const [mensaje, setMensaje] = useState("");
  const [busqueda, setBusqueda] = useState("");
  const [manzanas, setManzanas] = useState<Manzana[]>([]);
  const [guardando, setGuardando] = useState(false);
  const [busquedaUsuario, setBusquedaUsuario] = useState("");
  const [cambiando, setCambiando] = useState<string[]>([]);
  const enCurso = useRef(new Set<string>());
  const [errorUsuario, setErrorUsuario] = useState("");
  const [errorManzana, setErrorManzana] = useState("");

  const cargar = useCallback(async () => {
    const db = crearClienteNavegador();
    const [p, z, s] = await Promise.all([
      db.from("perfiles").select("*").order("nombre_completo"),
      db.from("zonas").select("*").order("numero"),
      db.from("sectores").select("*").order("numero"),
    ]);
    setSectores((s.data ?? []) as Sector[]);
    setPerfiles((p.data ?? []) as Perfil[]);
    setZonas((z.data ?? []) as Zona[]);
  }, []);

  useEffect(() => {
    if (!esAdmin) {
      router.replace("/mapa");
      return;
    }
    void cargar();
  }, [esAdmin, router, cargar]);

  if (!esAdmin) return null;

  async function crear(e: FormEvent) {
    e.preventDefault();
    setMensaje("");
    setGuardando(true);
    const r = await fetch("/api/admin/usuarios", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(nuevo),
    });
    setGuardando(false);
    if (!r.ok) {
      setMensaje((await r.json()).error ?? "No se pudo crear el usuario.");
      return;
    }
    setMensaje(`Usuario ${nuevo.usuario} creado exitosamente. Entréguele su contraseña en privado.`);
    setNuevo(NUEVO);
    void cargar();
  }

  // El botón queda deshabilitado hasta que la lista se vuelve a cargar; la referencia frena además dos toques seguidos.
  async function alternarActivo(p: Perfil) {
    if (enCurso.current.has(p.id)) return;
    enCurso.current.add(p.id);
    setCambiando((l) => [...l, p.id]);
    setErrorUsuario("");
    const { data, error } = await crearClienteNavegador().from("perfiles").update({ activo: !p.activo }).eq("id", p.id).select("id");
    // Sin error y sin filas: las políticas de la base no dejaron cambiarlo.
    if (error) setErrorUsuario("No se pudo actualizar el estado del usuario.");
    else if (!data?.length) setErrorUsuario("No tiene permiso para cambiar este usuario.");
    await cargar();
    enCurso.current.delete(p.id);
    setCambiando((l) => l.filter((x) => x !== p.id));
  }

  async function buscar(e: FormEvent) {
    e.preventDefault();
    setErrorManzana("");
    const { data } = await crearClienteNavegador()
      .from("manzanas")
      .select("*")
      .ilike("codigo", `%${busqueda.trim()}%`)
      .order("codigo")
      .limit(30);
    setManzanas((data ?? []) as Manzana[]);
  }

  async function alternarManzana(m: Manzana) {
    setErrorManzana("");
    const { data, error } = await crearClienteNavegador().from("manzanas").update({ activa: !m.activa }).eq("id", m.id).select("id");
    // Sin error y sin filas: las políticas de la base no dejaron cambiarlo.
    if (error || !data?.length) {
      setErrorManzana(error ? "No se pudo actualizar la manzana." : "No tiene permiso para cambiar esta manzana.");
      return;
    }
    setManzanas((l) => l.map((x) => (x.id === m.id ? { ...x, activa: !x.activa } : x)));
  }

  // Vacío mientras no se sepa el nombre: así no dice «Todas las zonas» de quien tiene una sola.
  const alcance = (p: Perfil) => {
    if (p.sector_id) { const s = sectores.find((x) => x.id === p.sector_id); return s ? `Sector ${s.numero}` : ""; }
    return p.zona_id ? zonas.find((z) => z.id === p.zona_id)?.nombre ?? "" : "Todas las zonas";
  };
  const columnasUsuarios: Columna<Perfil>[] = [
    { titulo: "Usuario", celda: (p) => <span className="quien"><Avatar nombre={p.nombre_completo} /><span><b>{p.nombre_completo}</b>{p.id === perfil.id && <small>Su cuenta actual</small>}</span></span>, orden: (p) => p.nombre_completo },
    { titulo: "Rol", celda: (p) => ETIQUETA_ROL[p.rol], orden: (p) => ETIQUETA_ROL[p.rol] },
    columnaZona<Perfil>(alcance),
    { titulo: "Estado", celda: (p) => <span className={`badge ${p.activo ? "badge-exito" : "badge-aviso"}`}>{p.activo ? "Activo" : "Inactivo"}</span>, orden: (p) => (p.activo ? 0 : 1) },
    { titulo: "Acción", celda: (p) => (p.id === perfil.id ? null : <button type="button" className={`boton ${p.activo ? "peligro" : "secundario"}`} disabled={cambiando.includes(p.id)} onClick={() => void alternarActivo(p)}>{p.activo ? "Desactivar" : "Activar"}</button>) },
  ];

  return (
    <div className="pila">
      {/* Encabezado */}
      <div style={{ display: "flex", flexWrap: "wrap", alignItems: "center", justifyContent: "space-between", gap: 14 }}>
        <div>
          <h1>
            <ShieldCheck size={28} style={{ color: "var(--marca)" }} />
            <span>Panel de administración</span>
          </h1>
          <p className="tenue">
            Gestión de usuarios coordinadores, roles de acceso y catálogo cartográfico
          </p>
        </div>
        <Link href="/administracion/importar" className="boton secundario">
          <UploadCloud size={18} />
          <span>Importar desde Google Forms</span>
        </Link>
      </div>

      {mensaje && (
        <div
          className="aviso"
          style={{
            background: mensaje.includes("exitosamente") ? "var(--exito-fondo)" : "var(--aviso-fondo)",
            borderColor: mensaje.includes("exitosamente") ? "var(--exito-borde)" : "var(--aviso-borde)",
            color: mensaje.includes("exitosamente") ? "var(--exito-texto)" : "var(--aviso-texto)",
          }}
          role="status"
        >
          {mensaje.includes("exitosamente") ? <CheckCircle2 size={18} /> : <AlertCircle size={18} />}
          <span>{mensaje}</span>
        </div>
      )}

      {/* Crear Usuario */}
      <section className="tarjeta pila">
        <h2>
          <UserPlus size={22} style={{ color: "var(--marca)" }} />
          <span>Crear nuevo usuario coordinador</span>
        </h2>
        <form className="pila" onSubmit={crear}>
          <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(260px, 1fr))", gap: 14 }}>
            <label className="campo">
              <span><User size={15} /> Nombre completo</span>
              <input
                required
                placeholder="Ej: Daniel Gómez"
                value={nuevo.nombre_completo}
                onChange={(e) => setNuevo({ ...nuevo, nombre_completo: e.target.value })}
              />
            </label>

            <label className="campo">
              <span><User size={15} /> Usuario para ingresar</span>
              <input
                required
                autoCapitalize="none"
                placeholder="Ej: daniel"
                autoComplete="off"
                value={nuevo.usuario}
                onChange={(e) => setNuevo({ ...nuevo, usuario: e.target.value })}
              />
            </label>

            <label className="campo">
              <span><Lock size={15} /> Contraseña inicial (mínimo 8 car.)</span>
              <input
                type="password"
                required
                minLength={8}
                placeholder="••••••••"
                autoComplete="new-password"
                value={nuevo.password}
                onChange={(e) => setNuevo({ ...nuevo, password: e.target.value })}
              />
            </label>

            <label className="campo">
              <span><ShieldCheck size={15} /> Rol en la plataforma</span>
              <select
                value={nuevo.rol}
                onChange={(e) => setNuevo({ ...nuevo, rol: e.target.value as Rol })}
              >
                <option value="lider_zona">{ETIQUETA_ROL.lider_zona}</option>
                <option value="coordinador_zona">{ETIQUETA_ROL.coordinador_zona}</option>
                <option value="coordinador_sector">{ETIQUETA_ROL.coordinador_sector}</option>
                <option value="administrador">{ETIQUETA_ROL.administrador}</option>
              </select>
            </label>

            {nuevo.rol === "coordinador_sector" && (
              <label className="campo">
                <span><Layers size={15} /> Sector asignado</span>
                <select required value={nuevo.sector_id} onChange={(e) => setNuevo({ ...nuevo, sector_id: e.target.value })}>
                  <option value="">Seleccione un sector...</option>
                  {sectores.map((s) => (
                    <option key={s.id} value={s.id}>Sector {s.numero}</option>
                  ))}
                </select>
              </label>
            )}

            {(nuevo.rol === "coordinador_zona" || nuevo.rol === "lider_zona") && (
              <label className="campo">
                <span><Layers size={15} /> Zona asignada</span>
                <select
                  required
                  value={nuevo.zona_id}
                  onChange={(e) => setNuevo({ ...nuevo, zona_id: e.target.value })}
                >
                  <option value="">Seleccione una zona...</option>
                  {zonas.map((z) => (
                    <option key={z.id} value={z.id}>
                      {z.nombre} · Sector {sectores.find((s) => s.id === z.sector_id)?.numero}
                    </option>
                  ))}
                </select>
              </label>
            )}
          </div>

          <div style={{ display: "flex", justifyContent: "flex-end" }}>
            <button className="boton" disabled={guardando}>
              <UserPlus size={16} />
              <span>{guardando ? "Creando usuario..." : "Registrar usuario"}</span>
            </button>
          </div>
        </form>
      </section>

      {/* Tabla de Usuarios */}
      <section className="pila">
        <h2>
          <Users size={22} style={{ color: "var(--marca)" }} />
          <span>Usuarios y coordinadores ({perfiles.length})</span>
        </h2>
        <div className="filtros">
          <Buscador valor={busquedaUsuario} alCambiar={setBusquedaUsuario} ayuda="Buscar por nombre" />
        </div>
        <AvisoAccion texto={errorUsuario} />
        <TablaDatos nombre="Usuarios" columnas={columnasUsuarios} filas={filtrarFilas(perfiles, busquedaUsuario, (p) => p.nombre_completo)}
          inicial={{ titulo: "Usuario", descendente: false }} reinicio={busquedaUsuario}
          vacio={perfiles.length > 0 && <Vacio icono={<Users size={26} />} titulo="Ningún usuario coincide con la búsqueda" texto="Pruebe con menos palabras." />} />
      </section>

      {/* Gestión de Manzanas */}
      <section className="tarjeta pila">
        <div>
          <h2>
            <MapPin size={22} style={{ color: "var(--marca)" }} />
            <span>Gestión del catálogo de manzanas</span>
          </h2>
          <p className="tenue" style={{ marginTop: 4 }}>
            Active o desactive manzanas cartográficas para ajustar los cálculos de avance y visibilidad en el mapa.
          </p>
        </div>

        <form className="fila" onSubmit={buscar}>
          <label className="campo" style={{ flex: 1, minWidth: 200 }}>
            <span>Código de manzana</span>
            <input
              placeholder="Ej: Z1-014"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
            />
          </label>
          <button className="boton secundario" style={{ alignSelf: "flex-end" }}>
            <Search size={16} />
            <span>Buscar</span>
          </button>
        </form>

        <AvisoAccion texto={errorManzana} />

        {manzanas.length > 0 && (
          <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(240px, 1fr))", gap: 10 }}>
            {manzanas.map((m) => (
              <div
                key={m.id}
                style={{
                  padding: 12,
                  borderRadius: "var(--radio-sm)",
                  border: "1px solid var(--linea)",
                  background: "var(--superficie-pura)",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                }}
              >
                <div>
                  <b style={{ display: "block" }}>{m.codigo}</b>
                  <span className={`badge ${m.activa ? "badge-exito" : "badge-aviso"}`} style={{ fontSize: "0.72rem" }}>
                    {m.activa ? "Activa" : "Inactiva"}
                  </span>
                </div>
                <button
                  type="button"
                  className="boton secundario"
                  onClick={() => void alternarManzana(m)}
                >
                  {m.activa ? "Desactivar" : "Activar"}
                </button>
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
