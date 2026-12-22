import { planoNocturno } from "@/lib/plano";

const plano = planoNocturno();

/** Fondo decorativo del barrio encendido. */
export default function Plano({ className }: { className?: string }) {
  return (
    <svg className={className} viewBox="0 0 600 560" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
      <rect width="600" height="560" fill="#0f1f4d" />
      <g transform="rotate(-14 300 280)">
        <path d={plano.manzanas} fill="#162961" fillOpacity=".5" />
        <path d={plano.apagadas} fill="#233a80" />
        <path d={plano.encendidas} fill="#f5b700" />
      </g>
    </svg>
  );
}
