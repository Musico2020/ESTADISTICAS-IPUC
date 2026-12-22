// Plano de un barrio de noche con algunas casas encendidas. Es un dibujo: no usa casas ni datos reales.
// La app dibuja el mismo (movil/lib/ui/plano.dart); el azar es fijo para que servidor y navegador coincidan.
export function planoNocturno() {
  let k = 7;
  const azar = () => (k = (k * 16807) % 2147483647) / 2147483647;
  const caja = (x: number, y: number, ancho: number, alto: number) => `M${x} ${y}h${ancho}v${alto}h-${ancho}z`;
  let manzanas = "", apagadas = "", encendidas = "";
  for (let y = -120; y < 700; y += 78) {
    for (let x = -120; x < 740; x += 122) {
      manzanas += caja(x, y, 106, 62);
      for (let i = 0; i < 5; i++) {
        for (let j = 0; j < 2; j++) {
          const casa = caja(x + 6 + i * 19.5, y + 7 + j * 26, 15, 21);
          if (azar() < 0.13) encendidas += casa; else apagadas += casa;
        }
      }
    }
  }
  return { manzanas, apagadas, encendidas };
}
