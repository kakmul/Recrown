import * as THREE from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";
import { MeshoptDecoder } from "three/addons/libs/meshopt_decoder.module.js";

/**
 * The 3D head behind the first two sections.
 *
 * The model's frame is the one the app uses: the head, chin to crown, is one unit tall and
 * centered on the origin, facing +Z with +Y up. Neck and shoulders hang below it, to -1.63.
 */

/** Where the head sits in the picture: its center, and its height, in CSS pixels. */
export type Place = { x: number; y: number; height: number };

type Pose = { yaw: number; pitch: number };

const HERO: Pose = { yaw: -0.58, pitch: 0.2 };
/** Front, left side, right side, top, back, and then the finished model. */
const POSES: Pose[] = [
  { yaw: 0, pitch: 0.06 },
  { yaw: -Math.PI / 2, pitch: 0.05 },
  { yaw: Math.PI / 2, pitch: 0.05 },
  { yaw: Math.PI, pitch: 1.02 },
  { yaw: Math.PI, pitch: 0.12 },
  { yaw: Math.PI * 2 - 0.5, pitch: 0.24 },
];

/** The outline of the head from chin to crown: y, center x, center z, half width, half depth. */
const OUTLINE = [
  [-0.5, 0.007, -0.04, 0.303, 0.443],
  [-0.4, 0.016, -0.002, 0.267, 0.39],
  [-0.3, 0.014, 0.051, 0.304, 0.416],
  [-0.2, 0.009, 0.058, 0.321, 0.445],
  [-0.1, 0.007, 0.028, 0.343, 0.437],
  [0, -0.004, 0.005, 0.36, 0.432],
  [0.1, -0.004, 0.002, 0.356, 0.446],
  [0.2, 0.001, -0.008, 0.372, 0.432],
  [0.3, 0.002, -0.02, 0.342, 0.383],
  [0.35, 0.009, -0.008, 0.311, 0.364],
  [0.4, -0.002, -0.004, 0.257, 0.323],
  [0.45, -0.003, -0.01, 0.188, 0.246],
  [0.5, -0.004, -0.035, 0.067, 0.086],
];

const FOV = 24;
const DOTS = 5200;
const GOLDEN_ANGLE = 2.39996322972865;
const GOLD = new THREE.Color("#edbe62");
const MINT = new THREE.Color("#8fddbe");

const clamp = (v: number, low = 0, high = 1) => Math.min(high, Math.max(low, v));
const mix = (a: number, b: number, t: number) => a + (b - a) * t;
const smooth = (t: number) => {
  const x = clamp(t);
  return x * x * (3 - 2 * x);
};

function outlineAt(y: number) {
  const at = clamp(y, -0.5, 0.5);
  let i = OUTLINE.findIndex((row) => row[0] >= at);
  if (i <= 0) i = 1;
  const a = OUTLINE[i - 1];
  const b = OUTLINE[i];
  const t = (at - a[0]) / (b[0] - a[0]);
  return a.map((v, n) => mix(v, b[n], t));
}

export class HeadStage {
  /** Called once the head can be seen. */
  onReady?: () => void;

  private renderer: THREE.WebGLRenderer;
  private scene = new THREE.Scene();
  private camera = new THREE.PerspectiveCamera(FOV, 1, 0.1, 30);
  /** Tilts toward the viewer; the turning head sits inside it. */
  private tilt = new THREE.Group();
  private head = new THREE.Group();
  private ring: THREE.Mesh<THREE.TorusGeometry, THREE.MeshBasicMaterial>;
  private dots?: THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private skin = {
    uReveal: { value: 2 },
    uScanY: { value: 0 },
    uGlow: { value: 0 },
    uGold: { value: GOLD },
    uMint: { value: MINT },
  };

  private size = { w: 1, h: 1 };
  private heroPlace: Place = { x: 0, y: 0, height: 1 };
  private scanPlace: Place = { x: 0, y: 0, height: 1 };
  /** Where scrolling wants things, and where they are on their way there. */
  private goal = { hero: 0, step: 0 };
  private now = { hero: 0, step: 0 };
  private drag = { yaw: 0, pitch: 0, held: false, idle: 0 };

  private frame = 0;
  private last = 0;
  private clock = 0;
  /** Seconds since the model arrived; the opening plays over the first few. */
  private opening = 0;
  private loaded = false;
  private disposed = false;

  constructor(
    canvas: HTMLCanvasElement,
    private still: boolean,
  ) {
    this.renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: true, powerPreference: "high-performance" });
    this.renderer.setClearColor(0x000000, 0);

    this.scene.add(this.tilt);
    this.tilt.add(this.head);

    this.scene.add(new THREE.HemisphereLight(0xf1f4ee, 0x4a6358, 2.5));
    const key = new THREE.DirectionalLight(0xfff1df, 1.35);
    key.position.set(-1.6, 1.8, 2.6);
    const rim = new THREE.DirectionalLight(0x8fdebf, 2.3);
    rim.position.set(2.4, 1.1, -2);
    const back = new THREE.DirectionalLight(0x8fdebf, 1.0);
    back.position.set(-2.4, 0.9, -1.6);
    this.scene.add(key, rim, back);

    const torus = new THREE.TorusGeometry(1, 0.0048, 10, 160);
    torus.rotateX(Math.PI / 2);
    this.ring = new THREE.Mesh(
      torus,
      new THREE.MeshBasicMaterial({ color: GOLD, transparent: true, opacity: 0, depthWrite: false }),
    );
    this.ring.renderOrder = 3;
    this.head.add(this.ring);
  }

  async load(url: string) {
    const loader = new GLTFLoader();
    loader.setMeshoptDecoder(MeshoptDecoder);
    const file = await loader.loadAsync(url);
    if (this.disposed) return;

    file.scene.updateMatrixWorld(true);
    let source: THREE.Mesh | undefined;
    file.scene.traverse((node) => {
      if (!source && (node as THREE.Mesh).isMesh) source = node as THREE.Mesh;
    });
    if (!source) throw new Error("The head model has no mesh");

    const geometry = unpacked(source);
    const material = source.material as THREE.MeshStandardMaterial;
    this.dressSkin(material);
    const mesh = new THREE.Mesh(geometry, material);
    mesh.renderOrder = 1;
    this.head.add(mesh);
    this.addDots(geometry);

    await this.renderer.compileAsync(this.scene, this.camera).catch(() => {});
    if (this.disposed) return;
    this.loaded = true;
    // Someone who has already scrolled on doesn't need the opening.
    this.opening = this.still || this.goal.hero > 0.2 ? 99 : 0;
    this.onReady?.();
    if (!this.frame) this.draw(0);
  }

  /** Adds the scan line, the opening reveal and the fade at the chest to the skin. */
  private dressSkin(material: THREE.MeshStandardMaterial) {
    material.roughness = 0.78;
    material.metalness = 0;
    material.transparent = true;
    material.depthWrite = true;
    // Some of the scan's triangles are wound the wrong way round. Drawing both sides closes
    // the pinholes they would leave, and the shader keeps their light like their neighbors'.
    material.side = THREE.DoubleSide;
    if (material.map) material.map.anisotropy = Math.min(8, this.renderer.capabilities.getMaxAnisotropy());
    material.onBeforeCompile = (shader) => {
      Object.assign(shader.uniforms, this.skin);
      shader.vertexShader = shader.vertexShader
        .replace("#include <common>", "#include <common>\nvarying vec3 vHead;")
        .replace("#include <begin_vertex>", "#include <begin_vertex>\nvHead = position;");
      shader.fragmentShader = shader.fragmentShader
        .replace(
          "#include <common>",
          `#include <common>
          varying vec3 vHead;
          uniform float uReveal; uniform float uScanY; uniform float uGlow;
          uniform vec3 uGold; uniform vec3 uMint;`,
        )
        .replace(
          "#include <clipping_planes_fragment>",
          `#include <clipping_planes_fragment>
          if (vHead.y < uReveal) discard;`,
        )
        .replace("#include <normal_fragment_begin>", "#include <normal_fragment_begin>\nnormal = normalize(vNormal);")
        .replace(
          "#include <opaque_fragment>",
          `float off = vHead.y - uScanY;
          float line = exp(-pow(off / 0.006, 2.0));
          float halo = exp(-pow(off / 0.05, 2.0));
          outgoingLight += uGlow * (line * (uGold * 1.1 + 0.35) + halo * uMint * 0.26);
          diffuseColor.a *= smoothstep(-1.5, -0.86, vHead.y);
          #include <opaque_fragment>`,
        );
    };
  }

  /** Dots that start as the Recrown mark, a hair whorl, and settle onto the head. */
  private addDots(geometry: THREE.BufferGeometry) {
    const from = geometry.getAttribute("position");
    const count = from.count;
    const target = new Float32Array(DOTS * 3);
    const start = new Float32Array(DOTS * 3);
    const seed = new Float32Array(DOTS);
    let filled = 0;
    let pick = 0;
    while (filled < DOTS && pick < DOTS * 12) {
      // A fixed stride through the vertices, so the dots are the same on every visit.
      const v = (pick * 7919 + 13) % count;
      pick += 1;
      if (from.getY(v) < -1.15) continue;
      target.set([from.getX(v), from.getY(v), from.getZ(v)], filled * 3);
      const share = (filled + 0.5) / DOTS;
      const radius = Math.sqrt(share) * 0.6;
      const angle = filled * GOLDEN_ANGLE;
      start.set([Math.cos(angle) * radius, Math.sin(angle) * radius, 0], filled * 3);
      seed[filled] = share;
      filled += 1;
    }
    const dots = new THREE.BufferGeometry();
    dots.setAttribute("position", new THREE.BufferAttribute(start, 3));
    dots.setAttribute("aTarget", new THREE.BufferAttribute(target, 3));
    dots.setAttribute("aSeed", new THREE.BufferAttribute(seed, 1));
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      uniforms: {
        uHead: { value: new THREE.Matrix4() },
        uMorph: { value: 0 },
        uAlpha: { value: 0 },
        /** Dots above this height are gone: the scan has turned them into skin. */
        uBelow: { value: 2 },
        uSize: { value: 2 },
        /** With a trail, only the dots around the scan line show. */
        uTrail: { value: 0 },
        uScanY: { value: 0 },
        uGold: { value: GOLD },
        uMint: { value: MINT },
      },
      vertexShader: `
        attribute vec3 aTarget; attribute float aSeed;
        uniform mat4 uHead; uniform float uMorph, uAlpha, uBelow, uSize, uTrail, uScanY;
        varying float vAlpha; varying float vSeed;
        void main() {
          float t = clamp(uMorph * 1.7 - aSeed * 0.7, 0.0, 1.0);
          t = t * t * (3.0 - 2.0 * t);
          vec3 landed = (uHead * vec4(aTarget * 1.008, 1.0)).xyz;
          vec3 p = mix(position, landed, t);
          p.z += sin(t * 3.14159) * 0.35;
          vec4 view = viewMatrix * vec4(p, 1.0);
          gl_Position = projectionMatrix * view;
          gl_PointSize = uSize * mix(0.7 + aSeed * 1.1, 1.0, t);
          vSeed = aSeed;
          vAlpha = uAlpha * step(aTarget.y, uBelow) * mix(1.0, smoothstep(-1.15, -0.55, aTarget.y), t)
            * mix(1.0, exp(-abs(aTarget.y - uScanY) * 11.0), uTrail);
        }`,
      fragmentShader: `
        uniform vec3 uGold, uMint; varying float vAlpha; varying float vSeed;
        void main() {
          float d = length(gl_PointCoord - 0.5);
          float a = smoothstep(0.5, 0.36, d) * vAlpha;
          if (a < 0.01) discard;
          gl_FragColor = vec4(mix(uGold, uMint, step(0.82, fract(vSeed * 97.0)) * 0.8), a);
          #include <colorspace_fragment>
        }`,
    });
    this.dots = new THREE.Points(dots, material);
    this.dots.frustumCulled = false;
    this.dots.renderOrder = 2;
    this.scene.add(this.dots);
  }

  resize(w: number, h: number, hero: Place, scan: Place) {
    this.size = { w, h };
    this.heroPlace = hero;
    this.scanPlace = scan;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, w < 760 ? 2.5 : 2));
    this.renderer.setSize(w, h, false);
    if (!this.frame) this.draw(0);
  }

  /** `hero` runs 0 to 1 as the first screen leaves; `step` 0 to 5 through the poses. */
  setProgress(hero: number, step: number) {
    this.goal.hero = hero;
    this.goal.step = step;
  }

  grab() {
    this.drag.held = true;
  }

  turn(dx: number, dy: number) {
    this.drag.yaw += dx * 0.0085;
    this.drag.pitch = clamp(this.drag.pitch + dy * 0.005, -0.3, 0.95);
  }

  release() {
    this.drag.held = false;
    this.drag.idle = 0;
  }

  start() {
    if (this.frame) return;
    this.last = performance.now();
    const loop = (time: number) => {
      this.frame = requestAnimationFrame(loop);
      const dt = Math.min(0.05, (time - this.last) / 1000);
      this.last = time;
      this.draw(dt);
    };
    this.frame = requestAnimationFrame(loop);
  }

  stop() {
    cancelAnimationFrame(this.frame);
    this.frame = 0;
  }

  dispose() {
    this.disposed = true;
    this.stop();
    this.scene.traverse((node) => {
      const mesh = node as THREE.Mesh;
      mesh.geometry?.dispose();
      const material = mesh.material as THREE.MeshStandardMaterial | undefined;
      material?.map?.dispose();
      material?.dispose?.();
    });
    this.renderer.dispose();
  }

  private draw(dt: number) {
    this.clock += dt;
    if (this.loaded) this.opening += dt;

    // Follow the scroll with a little weight, so a wheel click doesn't jerk the head.
    const pull = dt === 0 ? 1 : 1 - Math.exp(-dt * 9);
    this.now.hero = mix(this.now.hero, this.goal.hero, pull);
    this.now.step = mix(this.now.step, this.goal.step, pull);
    const hero = smooth(this.now.hero);

    // A turned head glides home a moment after it is let go.
    if (!this.drag.held) {
      this.drag.idle += dt;
      if (this.drag.idle > 1.2) {
        this.drag.yaw = Math.atan2(Math.sin(this.drag.yaw), Math.cos(this.drag.yaw));
        const home = Math.exp(-dt * 2.6);
        this.drag.yaw *= home;
        this.drag.pitch *= home;
      }
    }

    const i = Math.min(POSES.length - 2, Math.floor(this.now.step));
    const t = this.now.step - i;
    const model = smooth((this.now.step - 4) / 1);
    const sway = this.still ? 0 : Math.sin(this.clock * 0.55) * 0.14 * Math.max(1 - hero, model);
    const yaw = mix(HERO.yaw, mix(POSES[i].yaw, POSES[i + 1].yaw, t), hero);
    const pitch = mix(HERO.pitch, mix(POSES[i].pitch, POSES[i + 1].pitch, t), hero);
    this.head.rotation.y = yaw + sway + this.drag.yaw;
    this.tilt.rotation.x = clamp(pitch + this.drag.pitch, -0.2, 1.3);

    // Frame the head: its height sets the distance, its center shifts the picture.
    const { w, h } = this.size;
    const height = mix(this.heroPlace.height, this.scanPlace.height, hero);
    const x = mix(this.heroPlace.x, this.scanPlace.x, hero);
    const y = mix(this.heroPlace.y, this.scanPlace.y, hero);
    this.camera.aspect = w / h;
    this.camera.position.z = h / (height * 2 * Math.tan(THREE.MathUtils.degToRad(FOV / 2)));
    this.camera.setViewOffset(w, h, w / 2 - x, h / 2 - y, w, h);

    // The opening: the mark becomes the head's dots, then the scan turns dots into skin.
    const morph = clamp(this.opening / 1.5);
    const reveal = smooth((this.opening - 1.25) / 1.9);
    const line = mix(0.56, -1.7, reveal);
    const opened = reveal >= 1;
    this.skin.uReveal.value = this.loaded ? (opened ? -9 : line) : 9;

    // The travelling scan, on the first screen and on the finished model.
    const sweep = this.still ? 0.28 : 0.04 + Math.cos((this.opening - 3.1) * 0.9) * 0.44;
    const scanY = opened ? sweep : line;
    const shown = (opened ? smooth((this.opening - 3.1) * 1.4) : smooth((this.opening - 1.1) * 5)) * Math.max(1 - hero * 1.6, model, 0);
    const inHead = smooth((scanY + 0.56) / 0.1);
    this.skin.uScanY.value = scanY;
    this.skin.uGlow.value = shown;
    const [, cx, cz, halfW, halfD] = outlineAt(scanY);
    this.ring.position.set(cx, clamp(scanY, -0.55, 0.5), cz);
    this.ring.scale.set(halfW + 0.045, 1, halfD + 0.045);
    this.ring.material.opacity = shown * inHead;

    if (this.dots) {
      this.head.updateWorldMatrix(true, false);
      const u = this.dots.material.uniforms;
      u.uHead.value.copy(this.head.matrixWorld);
      u.uMorph.value = morph;
      u.uBelow.value = opened ? 2 : line;
      u.uAlpha.value = opened ? model : smooth(this.opening / 0.5);
      u.uTrail.value = opened ? 1 : 0;
      u.uScanY.value = scanY;
      u.uSize.value = this.renderer.getPixelRatio() * clamp(height / 190, 1.7, 3.1);
      this.dots.visible = u.uAlpha.value > 0.01;
    }

    this.renderer.render(this.scene, this.camera);
  }
}

/** The mesh in plain floats and in the head's own frame, undoing the file's packing. */
function unpacked(mesh: THREE.Mesh) {
  const geometry = new THREE.BufferGeometry();
  const plain = (name: string, items: number) => {
    const from = mesh.geometry.getAttribute(name);
    const out = new Float32Array(from.count * items);
    for (let i = 0; i < from.count; i += 1) {
      for (let c = 0; c < items; c += 1) out[i * items + c] = from.getComponent(i, c);
    }
    return new THREE.BufferAttribute(out, items);
  };
  geometry.setAttribute("position", plain("position", 3));
  geometry.setAttribute("normal", plain("normal", 3));
  geometry.setAttribute("uv", plain("uv", 2));
  geometry.setIndex(mesh.geometry.getIndex());
  geometry.applyMatrix4(mesh.matrixWorld);
  return geometry;
}
