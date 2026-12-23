"use client";
import { useEffect, useMemo, useState, type ReactNode } from "react";
import { AlertTriangle, ArrowDown, ArrowUp, ArrowUpDown, Search } from "lucide-react";
import { ordenarFilas, TOPE, type Valor } from "@/lib/tabla";

export type Columna<F> = {
  titulo: string;
  celda: (f: F) => ReactNode;
  /** Sin orden, el encabezado no se puede tocar. */
  orden?: (f: F) => Valor;
  numero?: boolean;
  total?: (filas: F[]) => ReactNode;
};

const PAGINA = 50;

/** Tabla común: ordena al tocar el encabezado, totaliza todas las filas y en el celular cada fila es una tarjeta. */
export default function TablaDatos<F extends { id: string }>({ nombre, columnas, filas, inicial }: {
  nombre: string; columnas: Columna<F>[]; filas: F[];
  /** Orden al entrar: título de la columna. Sin él se respeta el orden en que llegan. */
  inicial?: { titulo: string; descendente: boolean };
}) {
  const [orden, setOrden] = useState(inicial);
  const [cuantas, setCuantas] = useState(PAGINA);
  const ordenadas = useMemo(() => {
    const valor = columnas.find((c) => c.titulo === orden?.titulo)?.orden;
    return valor && orden ? ordenarFilas(filas, valor, orden.descendente) : filas;
  }, [columnas, filas, orden]);
  const hayTotales = columnas.some((c) => c.total);
  // Los números empiezan de mayor a menor, que es lo que se busca primero.
  const ordenarPor = (titulo: string) => setOrden({
    titulo, descendente: titulo === inicial?.titulo ? inicial.descendente : !!columnas.find((c) => c.titulo === titulo)?.numero,
  });
  const clase = (c: Columna<F>) => (c.numero ? "numero" : undefined);

  return (
    <div className="pila" style={{ gap: 10 }}>
      {/* En el celular no hay encabezados: el orden se elige aquí. */}
      <div className="orden-celular">
        <label className="campo">
          <span>Ordenar por</span>
          <select value={orden?.titulo ?? ""} onChange={(e) => ordenarPor(e.target.value)}>
            {!inicial && <option value="" disabled>Elija una columna</option>}
            {columnas.filter((c) => c.orden).map((c) => <option key={c.titulo} value={c.titulo}>{c.titulo}</option>)}
          </select>
        </label>
        <button type="button" className="boton secundario" disabled={!orden} onClick={() => orden && setOrden({ ...orden, descendente: !orden.descendente })}>
          {orden?.descendente ? <ArrowDown size={16} /> : <ArrowUp size={16} />}
          {orden?.descendente ? "Descendente" : "Ascendente"}
        </button>
      </div>
      <div className="tabla-envoltura tabla-datos" tabIndex={0} role="region" aria-label={nombre}>
        <table>
          <caption className="solo-lector">{nombre}</caption>
          <thead>
            <tr>
              {columnas.map((c) => {
                const activo = orden?.titulo === c.titulo;
                return (
                  <th key={c.titulo} scope="col" className={clase(c)} aria-sort={activo ? (orden.descendente ? "descending" : "ascending") : undefined}>
                    {c.orden ? (
                      <button type="button" onClick={() => (activo ? setOrden({ titulo: c.titulo, descendente: !orden.descendente }) : ordenarPor(c.titulo))}>
                        {c.titulo}{activo ? (orden.descendente ? <ArrowDown size={14} /> : <ArrowUp size={14} />) : <ArrowUpDown size={14} className="sin-orden" />}
                      </button>
                    ) : <span>{c.titulo}</span>}
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody>
            {ordenadas.slice(0, cuantas).map((f) => (
              <tr key={f.id}>
                {columnas.map((c) => (
                  // El rótulo es texto de verdad para que en el celular lo lea también el lector de pantalla.
                  <td key={c.titulo} className={clase(c)}><span className="td-titulo">{c.titulo}</span><div>{c.celda(f)}</div></td>
                ))}
              </tr>
            ))}
          </tbody>
          {hayTotales && (
            <tfoot>
              <tr>
                {columnas.map((c, i) => (
                  <td key={c.titulo} className={clase(c)}>
                    {i === 0 ? `Total: ${filas.length}` : c.total ? <><span className="td-titulo">{c.titulo}</span><div>{c.total(filas)}</div></> : null}
                  </td>
                ))}
              </tr>
            </tfoot>
          )}
        </table>
      </div>
      {ordenadas.length > cuantas && (
        <button type="button" className="boton secundario" style={{ alignSelf: "center" }} onClick={() => setCuantas((n) => n + PAGINA)}>
          Ver más ({ordenadas.length - cuantas} sin mostrar)
        </button>
      )}
    </div>
  );
}

/** Se pone cuando la carga llegó a TOPE. `que` es el plural masculino de la lista: «cultos», «hogares». */
export function AvisoTope({ que }: { que: string }) {
  return (
    <p className="aviso" role="status">
      <AlertTriangle size={18} />
      <span>Se muestran solo los {TOPE.toLocaleString("es-CO")} {que} más recientes. Los totales y la búsqueda no cuentan los anteriores: use los filtros para verlos.</span>
    </p>
  );
}

/** Avisa cuando se hace una pausa al escribir: así la página no se vuelve a pintar (tabla, mapa) con cada letra. */
export function Buscador({ valor, alCambiar, ayuda }: { valor: string; alCambiar: (v: string) => void; ayuda: string }) {
  const [texto, setTexto] = useState(valor);
  // Si la página cambia la búsqueda (por ejemplo al limpiar filtros), la caja la sigue.
  const [anterior, setAnterior] = useState(valor);
  if (valor !== anterior) {
    setAnterior(valor);
    setTexto(valor);
  }
  useEffect(() => {
    const espera = setTimeout(() => alCambiar(texto), 250);
    return () => clearTimeout(espera);
  }, [texto, alCambiar]);
  return (
    <label className="buscador">
      <Search size={18} aria-hidden="true" />
      <input type="search" value={texto} onChange={(e) => setTexto(e.target.value)} placeholder={ayuda} aria-label={ayuda} />
    </label>
  );
}
