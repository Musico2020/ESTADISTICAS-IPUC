import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, Hanken_Grotesk } from "next/font/google";
import "./globals.css";

const letra = Hanken_Grotesk({ subsets: ["latin"], variable: "--letra", display: "swap" });
const titulo = Bricolage_Grotesque({ subsets: ["latin"], variable: "--letra-titulo", display: "swap" });

export const metadata: Metadata = {
  title: "Evangelismo IPUC Dangond",
  description: "Reportes, mapa y estadísticas de evangelismo de IPUC Barrio Dangond",
};

export const viewport: Viewport = { themeColor: "#0f1f4d" };

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="es" className={`${letra.variable} ${titulo.variable}`}>
      <body>{children}</body>
    </html>
  );
}
