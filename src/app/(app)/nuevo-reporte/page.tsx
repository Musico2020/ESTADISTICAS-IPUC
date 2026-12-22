"use client";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import FormularioReporte from "@/components/FormularioReporte";

export default function NuevoReporte() {
  const router = useRouter();
  return (
    <div className="pila">
      <div>
        <Link href="/reportes" className="boton fantasma" style={{ marginBottom: 12 }}>
          <ArrowLeft size={15} />
          <span>Volver a reportes</span>
        </Link>
        <h1>Nueva jornada de evangelismo</h1>
        <p className="tenue">
          Registre la actividad evangelística, manzanas alcanzadas y casos especiales detectados
        </p>
      </div>

      <FormularioReporte alGuardar={(id) => router.push(`/reportes/${id}`)} />
    </div>
  );
}
