"use client";
import Image from "next/image";
import { useState, type FormEvent } from "react";
import { AlertCircle } from "lucide-react";
import Plano from "@/components/Plano";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { aCorreo } from "@/lib/usuarios";

export default function Ingreso() {
  const [usuario, setUsuario] = useState("");
  const [password, setPassword] = useState("");
  const [mostrarClave, setMostrarClave] = useState(false);
  const [error, setError] = useState("");
  const [enviando, setEnviando] = useState(false);

  async function entrar(e: FormEvent) {
    e.preventDefault();
    setEnviando(true);
    setError("");
    const { error: fallo } = await crearClienteNavegador().auth.signInWithPassword({ email: aCorreo(usuario), password });
    if (fallo) {
      setError(fallo.name === "AuthRetryableFetchError" ? "No se pudo entrar. Revise su conexión e intente de nuevo." : "Usuario o contraseña incorrectos");
      setEnviando(false);
      return;
    }
    window.location.assign("/mapa");
  }

  return (
    <main className="ingreso">
      <Plano className="ingreso-plano" />
      <p className="ingreso-lema">Cada casa con culto enciende el barrio.</p>
      <div className="ingreso-tarjeta">
        <Image src="/logo-ipuc.png" alt="Logo de la Iglesia Pentecostal Unida de Colombia" width={117} height={82} preload unoptimized />
        <h1>Evangelismo IPUC Barrio Dangond</h1>
        <form className="pila" onSubmit={entrar}>
          <label className="campo">
            <span>Usuario</span>
            <input name="usuario" type="text" autoCapitalize="none" autoCorrect="off" spellCheck={false} autoComplete="username" required
              value={usuario} onChange={(e) => setUsuario(e.target.value)} />
          </label>
          <div className="campo">
            <label htmlFor="clave">Contraseña</label>
            <div className="ingreso-clave">
              <input id="clave" name="clave" type={mostrarClave ? "text" : "password"} autoComplete="current-password" required
                value={password} onChange={(e) => setPassword(e.target.value)} />
              <button type="button" onClick={() => setMostrarClave(!mostrarClave)}>{mostrarClave ? "Ocultar" : "Mostrar"}</button>
            </div>
          </div>
          {error && <p className="aviso aviso-peligro" role="alert"><AlertCircle size={18} /><span>{error}</span></p>}
          <button className="boton grande" disabled={enviando}>{enviando ? "Entrando..." : "Iniciar sesión"}</button>
        </form>
      </div>
    </main>
  );
}
