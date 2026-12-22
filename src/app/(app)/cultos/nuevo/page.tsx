"use client";
import { useRouter } from "next/navigation";
import FormularioCulto from "@/components/FormularioCulto";

export default function NuevoCulto() {
  const router = useRouter();
  return (
    <div className="pila">
      <h1>Nuevo culto</h1>
      <FormularioCulto alGuardar={(id) => router.push(`/cultos/${id}`)} />
    </div>
  );
}
