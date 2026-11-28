import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // BIS antes se escribía "VIS": los enlaces guardados siguen llevando a la sección.
  async redirects() {
    return [
      { source: "/vis", destination: "/bis", permanent: true },
      { source: "/vis/:ruta*", destination: "/bis/:ruta*", permanent: true },
    ];
  },
};

export default nextConfig;
