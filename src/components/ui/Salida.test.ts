import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

// Lo justo de React para correr useSalida: estado, refs y efectos.
const react = vi.hoisted(() => {
  type Gancho = { v?: unknown; deps?: unknown[]; limpiar?: (() => void) | void };
  let actual: { i: number; ganchos: Gancho[]; efectos: (() => void)[]; pintar: () => void };
  const gancho = (crear: () => Gancho) => (actual.ganchos[actual.i++] ??= crear());
  return {
    montar<T>(usar: () => T) {
      const c = { i: 0, ganchos: [] as Gancho[], efectos: [] as (() => void)[], salida: undefined as T, pintar, desmontar: () => c.ganchos.forEach((g) => g.limpiar?.()) };
      function pintar() {
        actual = c; c.i = 0; c.efectos = [];
        c.salida = usar();
        c.efectos.forEach((f) => f());
      }
      pintar();
      return c;
    },
    useState<T>(inicial: T) {
      const c = actual;
      const g = gancho(() => ({ v: inicial }));
      return [g.v as T, (v: T) => { g.v = v; c.pintar(); }] as const;
    },
    useRef: <T>(inicial: T) => gancho(() => ({ v: { current: inicial } })).v as { current: T },
    useEffect(f: () => void | (() => void), deps: unknown[]) {
      const g = gancho(() => ({}));
      if (g.deps && deps.every((d, i) => d === g.deps![i])) return;
      g.deps = deps;
      actual.efectos.push(() => { g.limpiar = f(); });
    },
  };
});
vi.mock("react", () => react);

type Oyente = (e: Evento) => void;
type Evento = { defaultPrevented: boolean; preventDefault(): void; stopPropagation(): void; stopImmediatePropagation(): void; [k: string]: unknown };
type Respuesta = boolean | (() => boolean);

/**
 * Una pestaña como la de Chromium: los movimientos del historial llegan después, un movimiento pedido mientras hay
 * otro pendiente se cuenta desde ese, y uno que vuelve a donde ya se está es un «Detener»: corta las peticiones de la
 * página (se cuentan en [cortes]). Con [limite] bota las entradas viejas y los índices bajan justo después de
 * pushState. Sin [conNavigation] es un navegador sin la Navigation API. Las primeras [otros] entradas son de otro
 * documento: llegar a una tarda más, no hay popstate y un «Detener» la cancela. Un movimiento nuevo reemplaza al
 * pendiente y cada uno tarda [tarda]. Sin la Navigation API se hacen en fila, uno tras otro, como dice la norma.
 */
async function pestana(rutas: string[], { limite = 0, conNavigation = true, otros = 0, tarda = 1 } = {}) {
  const absoluta = (u: string) => new URL(u, "http://x.co").href;
  let claves = 0;
  const entrada = (u: string, state: Record<string, unknown>) => ({ url: absoluta(u), state, key: "k" + claves++ });
  const historial = rutas.map((u) => entrada(u, { __NA: true }));
  let aqui = historial.length - 1, pendiente: number | null = null;
  const oyentes: Record<string, Oyente[]> = {};
  const respuestas: Respuesta[] = [];
  let perder = 0, cargando: ReturnType<typeof setTimeout> | undefined;
  const t = { preguntas: 0, cortes: 0, router: historial[aqui].url, documentos: [] as string[], foco: null as unknown };

  function emitir(tipo: string, datos: Record<string, unknown> = {}) {
    let parado = false;
    const e: Evento = { defaultPrevented: false, preventDefault() { e.defaultPrevented = true; }, stopPropagation() {}, stopImmediatePropagation() { parado = true; }, ...datos };
    for (const o of [...(oyentes[tipo] ?? [])]) { if (parado) break; o(e); }
    return e;
  }
  const fila: number[] = [];
  let andando = false, enMarcha: ReturnType<typeof setTimeout> | undefined;
  const llegar = (destino: number) => { aqui = destino; pendiente = null; emitir("popstate", { state: historial[aqui].state }); };
  function avanzar() {
    if (andando || !fila.length) return;
    andando = true;
    setTimeout(() => {
      andando = false;
      const destino = aqui + fila.shift()!;
      if (destino >= 0 && destino < historial.length) llegar(destino);
      avanzar();
    }, tarda);
  }
  function ir(pasos: number) {
    if (perder) { perder--; return; }
    if (pasos === 0) throw new Error("go(0) recarga la página");
    if (!conNavigation) { fila.push(pasos); avanzar(); return; }
    const destino = (pendiente ?? aqui) + pasos;
    if (destino < 0 || destino >= historial.length) return;
    clearTimeout(cargando);
    if (destino === aqui) { pendiente = null; t.cortes++; return; }
    pendiente = destino;
    if (destino < otros) { cargando = setTimeout(() => { t.documentos.push(historial[destino].url); }, 10); return; }
    clearTimeout(enMarcha);
    enMarcha = setTimeout(() => llegar(destino), tarda);
  }
  const history = {
    scrollRestoration: "auto",
    get state() { return historial[aqui].state; },
    pushState(state: Record<string, unknown>, _: string, url: string) {
      historial.splice(aqui + 1, Infinity, entrada(url, state)); aqui++;
      if (limite && historial.length > limite) setTimeout(() => { historial.shift(); aqui--; }, 0);
    },
    go: ir,
    back: () => ir(-1),
  };
  const descargar = (u: string) => { if (!emitir("beforeunload").defaultPrevented) t.documentos.push(u); };
  vi.stubGlobal("window", {
    history,
    ...(conNavigation ? { navigation: {
      get currentEntry() { return { index: aqui, key: historial[aqui].key }; },
      entries: () => historial.map((x, index) => ({ index, key: x.key, sameDocument: index >= otros })),
    } } : {}),
    location: { get href() { return historial[aqui].url; }, get pathname() { return new URL(historial[aqui].url).pathname; }, assign: descargar, replace: descargar },
    addEventListener: (tipo: string, o: Oyente) => { (oyentes[tipo] ??= []).push(o); },
    removeEventListener: (tipo: string, o: Oyente) => { oyentes[tipo] = (oyentes[tipo] ?? []).filter((x) => x !== o); },
    confirm: () => { t.preguntas++; const r = respuestas.shift() ?? false; return typeof r === "function" ? r() : r; },
  });
  vi.stubGlobal("document", { get activeElement() { return t.foco; } });
  class Ancla {
    target = "";
    href: string;
    constructor(u: string) { this.href = absoluta(u); }
    closest() { return this; }
    hasAttribute() { return false; }
    click(detail = 0) {
      if (emitir("click", { target: this, button: 0, detail }).defaultPrevented) return;
      // Como el Link de Next.
      history.pushState({ __NA: true }, "", this.href);
      t.router = this.href;
    }
  }
  vi.stubGlobal("HTMLAnchorElement", Ancla);

  // Igual que en la app: primero se carga el módulo (lo importa el menú) y después el router pone su oyente.
  vi.resetModules();
  const salida = await import("./Salida");
  (window.addEventListener as unknown as (t: string, o: Oyente) => void)("popstate", () => { t.router = historial[aqui].url; });

  const correr = () => vi.runAllTimersAsync();
  return Object.assign(t, {
    responder: (...r: Respuesta[]) => respuestas.push(...r),
    atras: () => ir(-1),
    /** El navegador bota sin avisar los próximos [n] movimientos. */
    perder: (n = 1) => { perder = n; },
    avanzar: (ms: number) => vi.advanceTimersByTimeAsync(ms),
    saltar: ir,
    correr,
    paso: () => vi.advanceTimersToNextTimerAsync(),
    pantalla: () => new URL(t.router).pathname,
    direccion: () => new URL(historial[aqui].url).pathname,
    historial: () => historial.map((x, i) => (i === aqui ? "*" : "") + new URL(x.url).pathname + (x.state.__salida ? "+" : "")).join(" "),
    enlace: (u: string) => { emitir("mousedown", { button: 0 }); new Ancla(u).click(1); },
    teclaEnter: (u: string) => { emitir("keydown"); new Ancla(u).click(0); },
    raton: (boton = 0) => emitir("mousedown", { button: boton }),
    tecla: () => emitir("keydown"),
    toque: () => { emitir("pointerdown"); emitir("mousedown", { button: 0 }); },
    recargaPide: () => emitir("beforeunload").defaultPrevented,
    cancelar: (cerrar: () => void) => salida.salir(cerrar),
    cerrarSesion: (seguir: () => void) => salida.salir(seguir),
    /** Un formulario con un solo campo. */
    formulario(inicial = "") {
      let texto = inicial;
      const c = react.montar(() => salida.useSalida({ texto }));
      const guardados = vi.fn();
      return {
        guardados,
        escribir(v: string) { texto = v; c.pintar(); },
        /** Lo que hace el formulario cuando responde el guardado. */
        responde: () => c.salida.terminar(() => {
          guardados();
          // Como el router de Next: la página nueva llega después, y con ella el formulario se desmonta.
          setTimeout(() => { history.pushState({ __NA: true }, "", "/ficha/7"); t.router = absoluta("/ficha/7"); c.desmontar(); }, 5);
        }),
        /** Con un «seguir» que no cambia de página. */
        terminar: (seguir: () => void) => c.salida.terminar(seguir),
        otro(v = "") { texto = v; c.salida.reiniciar({ texto: v }); },
        cerrar: c.desmontar,
      };
    },
  });
}

beforeEach(() => { vi.useFakeTimers(); });
afterEach(() => { vi.useRealTimers(); vi.unstubAllGlobals(); });

/** Lista -> formulario nuevo, con algo escrito. */
async function escrito() {
  const t = await pestana(["/lista", "/nuevo"]);
  const f = t.formulario();
  f.escribir("Ana");
  return { t, f };
}

describe("salir sin guardar: lo normal", () => {
  it("sin cambios, Atrás sale sin preguntar", async () => {
    const t = await pestana(["/lista", "/nuevo"]);
    t.formulario();
    t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([0, "/lista"]);
  });

  it("quedarse: ni con enlace ni con Atrás se mueve nada, y vuelve a preguntar", async () => {
    const { t } = await escrito();
    const antes = t.historial();
    t.enlace("/casos"); t.atras(); await t.correr(); t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla(), t.historial()]).toEqual([3, "/nuevo", antes]);
    expect(t.recargaPide()).toBe(true);
  });

  it("salir con Atrás llega a la lista; con un enlace no queda el formulario repetido", async () => {
    const uno = await escrito();
    uno.t.responder(true); uno.t.atras(); await uno.t.correr();
    expect([uno.t.preguntas, uno.t.pantalla(), uno.t.recargaPide()]).toEqual([1, "/lista", false]);

    const dos = await escrito();
    dos.t.responder(true); dos.t.enlace("/casos"); await dos.t.correr();
    expect([dos.t.preguntas, dos.t.pantalla(), dos.t.historial()]).toEqual([1, "/casos", "/lista /nuevo */casos"]);
  });

  it("guardar deja el historial como sin guarda", async () => {
    const { t, f } = await escrito();
    f.responde(); await t.correr();
    expect([t.preguntas, t.pantalla(), t.historial()]).toEqual([0, "/ficha/7", "/lista /nuevo */ficha/7"]);
  });

  it("cambiar y deshacer, o registrar otro: un Atrás basta", async () => {
    const uno = await escrito();
    uno.f.escribir("");
    uno.t.atras(); await uno.t.correr();
    expect([uno.t.preguntas, uno.t.pantalla()]).toEqual([0, "/lista"]);

    const dos = await escrito();
    dos.f.otro();
    dos.t.atras(); await dos.t.correr();
    expect([dos.t.preguntas, dos.t.pantalla()]).toEqual([0, "/lista"]);
  });

  it("un enlace a la misma página deja la guarda, aunque el router borre su marca", async () => {
    const { t } = await escrito();
    window.history.state.__salida = undefined;
    t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([1, "/nuevo"]);
    t.responder(true); t.enlace("/casos"); await t.correr();
    expect(t.historial()).toBe("/lista /nuevo */casos");
  });
});

describe("salir sin guardar: otro movimiento mientras se pregunta o se guarda", () => {
  /** Un segundo Atrás con la pregunta abierta: el navegador la cierra con «no» y sigue con el movimiento. */
  const otroAtras = (t: Awaited<ReturnType<typeof pestana>>) => () => { t.atras(); return false; };

  it("1a. dos Atrás seguidos: se queda en el formulario, con su dirección, y sigue protegido", async () => {
    const { t, f } = await escrito();
    const antes = t.historial();
    t.responder(otroAtras(t)); t.atras(); await t.correr();
    expect([t.direccion(), t.pantalla(), t.historial()]).toEqual(["/nuevo", "/nuevo", antes]);
    t.enlace("/lista"); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([2, "/nuevo"]);
    f.responde(); await t.correr();
    expect([t.pantalla(), t.historial()]).toEqual(["/ficha/7", "/lista /nuevo */ficha/7"]);
  });

  it("1b. la respuesta llega justo al quedarse: va a lo guardado, sin formulario repetido", async () => {
    const { t, f } = await escrito();
    t.atras(); await t.paso();
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla(), t.historial()]).toEqual([1, "/ficha/7", "/lista /nuevo */ficha/7"]);
  });

  it("2. la respuesta tardía no cierra el mismo formulario abierto de nuevo", async () => {
    const { t, f } = await escrito();
    t.responder(true); t.atras(); await t.correr(); f.cerrar();
    t.enlace("/nuevo"); const segundo = t.formulario(); segundo.escribir("Luz");
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla()]).toEqual([0, "/nuevo"]);
    t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([2, "/nuevo"]);
  });

  it("2. corrigiendo: ni la segunda corrección se cierra sola", async () => {
    const t = await pestana(["/lista", "/ficha/1"]);
    const primera = t.formulario("Ana"); primera.escribir("Ana X");
    t.responder(true); t.cancelar(primera.cerrar); await t.correr();
    const segunda = t.formulario("Ana"); segunda.escribir("Ana Y");
    primera.responde(); await t.correr();
    expect(primera.guardados).not.toHaveBeenCalled();
    expect(t.recargaPide()).toBe(true);
  });

  it("2. aceptar salir justo cuando llega la respuesta: sale, no salta a lo guardado", async () => {
    const { t, f } = await escrito();
    t.responder(true); t.atras(); await t.paso();
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla()]).toEqual([0, "/lista"]);
  });

  it("«Cancelar» mientras guarda la corrección: la respuesta recarga la ficha", async () => {
    const t = await pestana(["/lista", "/ficha/1"]);
    const f = t.formulario("Ana"); f.escribir("Ana X");
    t.responder(true); t.cancelar(f.cerrar); await t.correr();
    f.responde(); await t.correr();
    expect(f.guardados).toHaveBeenCalledOnce();
  });
});

describe("salir sin guardar: la guarda se reconoce por su sitio", () => {
  it("6. salir, Adelante dos veces, escribir y Atrás: sale de verdad", async () => {
    const { t, f } = await escrito();
    t.responder(true); t.atras(); await t.correr(); f.cerrar();
    t.saltar(1); await t.correr();
    const otro = t.formulario();
    t.saltar(1); await t.correr();
    otro.escribir("Luz");
    t.responder(true); t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([2, "/lista"]);
  });

  it("6. saltar a una entrada anterior con la misma dirección llega a esa", async () => {
    const t = await pestana(["/lista", "/nuevo", "/ficha/7", "/nuevo"]);
    t.formulario().escribir("Ana");
    t.responder(true); t.saltar(-3); await t.correr();
    expect(t.historial()).toBe("/lista */nuevo /ficha/7 /nuevo /nuevo+");
  });
});

describe("salir sin guardar: después de aceptar, y el cursor", () => {
  it("4. cerrar sesión: tocar la página mientras sale no vuelve a preguntar", async () => {
    const { t } = await escrito();
    t.responder(true); t.cerrarSesion(() => {}); await t.correr();
    t.toque(); t.tecla();
    expect(t.recargaPide()).toBe(false);
  });

  it("4. enlace aceptado y tocado otra vez: una sola pregunta", async () => {
    const { t } = await escrito();
    t.responder(true); t.enlace("/casos"); t.enlace("/casos"); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([1, "/casos"]);
  });

  it("5. con el ratón el cursor vuelve al campo; con el teclado no salta", async () => {
    const { t } = await escrito();
    const campo = { isConnected: true, closest: () => true, focus: vi.fn() };
    t.foco = campo; t.enlace("/casos");
    expect(campo.focus).toHaveBeenCalledOnce();
    t.raton(); t.foco = null; t.teclaEnter("/casos");
    t.cancelar(() => {});
    expect(campo.focus).toHaveBeenCalledOnce();
  });
});

describe("salir sin guardar: pestaña con el historial lleno", () => {
  /** Cuatro entradas como mucho: al poner la guarda se bota la más vieja. */
  async function lleno() {
    const t = await pestana(["/a", "/b", "/lista", "/nuevo"], { limite: 4 });
    const f = t.formulario();
    f.escribir("Ana"); await t.correr();
    return { t, f };
  }

  it("Atrás, quedarse y guardar: abre lo guardado una vez, y otro formulario sigue funcionando", async () => {
    const { t, f } = await lleno();
    t.atras(); await t.correr();
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla(), t.historial()]).toEqual([1, "/ficha/7", "/b /lista /nuevo */ficha/7"]);
    f.cerrar(); t.enlace("/nuevo"); await t.correr();
    const otro = t.formulario(); otro.escribir("Luz"); await t.correr();
    t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([2, "/nuevo"]);
    otro.responde(); await t.correr();
    expect([otro.guardados.mock.calls.length, t.pantalla()]).toEqual([1, "/ficha/7"]);
  });

  it("Atrás y aceptar: sale al primer toque", async () => {
    const { t } = await lleno();
    t.responder(true); t.atras(); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([1, "/lista"]);
  });
});

describe("salir sin guardar: dos Atrás mientras guarda", () => {
  it.each(["antes", "entre", "después"])("la respuesta llega %s de nuestro regreso: abre lo guardado, una vez y sin cortar nada", async (cuando) => {
    const { t, f } = await escrito();
    t.responder(() => { t.atras(); return false; });
    t.atras(); await t.paso(); // llega el primer Atrás, se pregunta y el segundo queda en camino
    if (cuando === "entre") await t.avanzar(2);
    if (cuando === "después") await t.correr();
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla(), t.historial(), t.cortes]).toEqual([1, "/ficha/7", "/lista /nuevo */ficha/7", 0]);
  });

  it("un enlace aceptado antes de volver espera el regreso: no queda el formulario repetido", async () => {
    const { t } = await escrito();
    t.responder(false, true);
    t.atras(); await t.paso(); t.enlace("/casos");
    expect(t.pantalla()).toBe("/nuevo"); // el clic espera
    await t.correr();
    expect([t.pantalla(), t.historial()]).toEqual(["/casos", "/lista /nuevo */casos"]);
  });
});

describe("salir sin guardar: un movimiento que no llega", () => {
  it.each([1, 2])("con el regreso perdido %i vez, guardar sigue funcionando", async (veces) => {
    const { t, f } = await escrito();
    t.responder(() => { t.perder(veces); return false; });
    t.atras(); await t.correr();
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla()]).toEqual([1, "/ficha/7"]);
  });

  it("sin la Navigation API: quedarse y guardar siguen como antes", async () => {
    const t = await pestana(["/lista", "/nuevo"], { conNavigation: false });
    const f = t.formulario(); f.escribir("Ana");
    const antes = t.historial();
    t.atras(); await t.correr();
    expect(t.historial()).toBe(antes); // volvió a la guarda
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.historial()]).toEqual([1, "/lista /nuevo */ficha/7"]);
  });
});

describe("salir sin guardar: aceptar y seguir en el mismo formulario", () => {
  it("«Cancelar» en una corrección con la respuesta en camino: recarga la ficha", async () => {
    const t = await pestana(["/lista", "/ficha/1"]);
    const f = t.formulario("Ana"); f.escribir("Ana X");
    t.responder(true); t.cancelar(() => setTimeout(f.cerrar, 5)); f.responde(); await t.correr();
    expect(f.guardados).toHaveBeenCalledOnce();
  });

  /** Se salta a una entrada anterior del mismo formulario y se acepta: el formulario sigue ahí. */
  async function saltado() {
    const t = await pestana(["/lista", "/nuevo", "/ficha/7", "/nuevo"]);
    const f = t.formulario(); f.escribir("Ana");
    t.responder(true); t.saltar(-2 - 1); await t.correr();
    return { t, f };
  }

  it("guardar abre lo guardado", async () => {
    const { t, f } = await saltado();
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla()]).toEqual([1, "/ficha/7"]);
  });

  it("si sigue escribiendo vuelve a preguntar", async () => {
    const { t, f } = await saltado();
    f.escribir("Ana María");
    expect(t.recargaPide()).toBe(true);
    t.enlace("/casos"); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([2, "/nuevo"]);
  });
});

describe("salir sin guardar: formulario abierto desde un marcador", () => {
  it("dos Atrás seguidos, el segundo a otro documento: se queda y se puede guardar", async () => {
    const t = await pestana(["/mapa", "/nuevo"], { otros: 1 });
    const f = t.formulario(); f.escribir("Ana");
    t.responder(() => { t.atras(); return false; });
    t.atras(); await t.correr();
    expect([t.documentos, t.direccion(), t.pantalla()]).toEqual([[], "/nuevo", "/nuevo"]);
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla()]).toEqual([1, "/ficha/7"]);
  });
});

describe("salir sin guardar: tiempos", () => {
  it("sin la Navigation API, dos Atrás al guardar: el formulario no se queda a la vista", async () => {
    const t = await pestana(["/lista", "/nuevo"], { conNavigation: false });
    const f = t.formulario(); f.escribir("Ana");
    t.responder(() => { t.atras(); return false; });
    t.atras(); await t.paso(); // el segundo Atrás y nuestro regreso quedan en fila
    f.responde(); await t.correr();
    expect([f.guardados.mock.calls.length, t.pantalla()]).toEqual([1, "/ficha/7"]);
  });

  it("un movimiento de un segundo se pide una sola vez: no se pasa de largo", async () => {
    const t = await pestana(["/lista", "/nuevo"], { tarda: 1000 });
    const f = t.formulario(); f.escribir("Ana");
    f.responde(); await t.correr();
    expect([t.pantalla(), t.historial()]).toEqual(["/ficha/7", "/lista /nuevo */ficha/7"]);
  });

  it("un enlace tocado antes de que llegue el regreso pregunta, aunque vaya adonde ya está la dirección", async () => {
    const { t } = await escrito();
    t.responder(() => { t.atras(); return false; });
    t.atras(); await t.paso(); await t.avanzar(2); // el segundo Atrás ya dejó la dirección en la lista
    t.enlace("/lista"); await t.correr();
    expect([t.preguntas, t.pantalla()]).toEqual([2, "/nuevo"]);
  });
});

describe("salir sin guardar: el cambio de página que se pierde", () => {
  it.each([["sigue ahí", false, 2], ["se cerró", true, 1]] as const)("si a los 8 s el formulario %s, seguir corre las veces debidas", async (_, cerrar, veces) => {
    const { t, f } = await escrito();
    const seguir = vi.fn();
    f.terminar(seguir); await t.avanzar(100);
    if (cerrar) f.cerrar();
    await t.avanzar(8000);
    expect(seguir).toHaveBeenCalledTimes(veces);
  });
});
