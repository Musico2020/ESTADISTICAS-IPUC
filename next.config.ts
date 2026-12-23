import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // exceljs solo se usa en el navegador. Si se empaqueta para el servidor, el unzipper 0.12 que fija
  // package.json detiene la compilación: pide @aws-sdk/client-s3, que no está instalado.
  serverExternalPackages: ["exceljs"],
  // BIS antes se escribía "VIS": los enlaces guardados siguen llevando a la sección.
  async redirects() {
    return [
      { source: "/vis", destination: "/bis", permanent: true },
      { source: "/vis/:ruta*", destination: "/bis/:ruta*", permanent: true },
    ];
  },
};

export default nextConfig;
