"use client";
import { useEffect, useRef, useState } from "react";
import { MapPinned } from "lucide-react";
import { Falta } from "./Controles";

type Props = {
  etiqueta: string; valor: string; error?: string; ayuda?: string;
  alCambiar: (v: string) => void;
  /** Se llama con el punto de la dirección para ubicar la casa en el mapa. */
  alUbicar: (lat: number, lon: number) => void;
};

/** Dirección escrita con un botón que la busca en el mapa, para cuando no se está en la casa o el GPS falla. */
export default function CampoDireccion({ etiqueta, valor, error, ayuda, alCambiar, alUbicar }: Props) {
  const [buscando, setBuscando] = useState(false);
  const [mensaje, setMensaje] = useState<{ texto: string; bien: boolean } | null>(null);
  // Si la dirección cambia desde fuera (una casa reciente), el mensaje anterior ya no corresponde.
  const [visto, setVisto] = useState(valor);
  if (visto !== valor) { setVisto(valor); setMensaje(null); }
  const escrito = useRef(valor);
  useEffect(() => { escrito.current = valor; }, [valor]);
  // La búsqueda tarda: al volver se usa el alUbicar de ahora (con la zona actual), o ninguno si el campo ya no está.
  const aplicar = useRef<Props["alUbicar"] | null>(null);
  useEffect(() => {
    aplicar.current = alUbicar;
    return () => { aplicar.current = null; };
  });

  async function ubicar() {
    if (!valor.trim()) { setMensaje({ texto: "Escriba primero la dirección.", bien: false }); return; }
    setBuscando(true);
    setMensaje(null);
    try {
      const r = await fetch(`/api/ubicar-direccion?texto=${encodeURIComponent(valor)}`);
      const datos = await r.json();
      // Mientras se buscaba cambió la dirección, o el formulario ya es otro: esta respuesta ya no corresponde.
      if (!aplicar.current || escrito.current !== valor) return;
      if (!r.ok) { setMensaje({ texto: datos.error ?? "No se pudo ubicar la dirección.", bien: false }); return; }
      aplicar.current(datos.lat, datos.lon);
      setMensaje({ texto: `Ubicada en el mapa como «${datos.leida}». Revise que la casa marcada sea la correcta.`, bien: true });
    } catch {
      setMensaje({ texto: "Sin conexión. Intente de nuevo o marque la casa tocando el mapa.", bien: false });
    } finally {
      setBuscando(false);
    }
  }

  return (
    <div className="campo">
      <span>{etiqueta}</span>
      <div className="campo-direccion">
        <input name="direccion" placeholder={ayuda} value={valor} onChange={(e) => { alCambiar(e.target.value); setMensaje(null); }}
          onKeyDown={(e) => { if (e.key === "Enter") { e.preventDefault(); void ubicar(); } }} />
        <button type="button" className="boton secundario" onClick={() => void ubicar()} disabled={buscando}>
          <MapPinned size={17} /><span>{buscando ? "Buscando..." : "Ubicar esta dirección"}</span>
        </button>
      </div>
      <Falta>{error}</Falta>
      {mensaje && <span className={mensaje.bien ? "tenue" : "error"} role="status" style={{ fontSize: "0.82rem" }}>{mensaje.texto}</span>}
    </div>
  );
}
