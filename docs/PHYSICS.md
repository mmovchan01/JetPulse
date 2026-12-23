# JetPulse — Physics Model, Verified Mirror Numbers & Roadmap (SI Units)

> **Education Boundary:** All vessel volumes, neck dimensions, and fuel doses are abstract educational parameters of a virtual model, **not** home-construction blueprints or fabrication guidance.

## Stage 1 Active Model — Coupled Reduced-Order Helmholtz Pulsejet (`scripts/sim/jam_jar_sim.gd`)

### State Variables (SI)
- Species masses: $m_{\text{air}}, m_{\text{fuel}}, m_{\text{prod}}$ (kg) + cartridge reserve $m_{\text{res}}$ (kg, `0..0.025 kg`).
- Gas temperature $T_g$ (K), pressure $P = (m_g/V) R_{\text{air}} T_g$ (Pa), gauge $\Delta P = P - P_{\text{amb}}$.
- Neck gas column velocity $v$ (m/s), mass flow $\dot{m} = \rho_{\text{eff}} A v$ (kg/s).
- Two-node wall temperature: $T_{w,\text{in}}, T_{w,\text{out}}$ (K), soot accumulation fraction `[0..1]`, glass crack damage `[0..1]`.
- Fixed timestep: $\Delta t = 0.00025\text{ s}$ (`4000 Hz`), seeded `RandomNumberGenerator`.

### Three Distinct Vessel Materials (`JamJarParams.VesselType`)
| Vessel | Volume $V$ | Wall mass / thickness | $k$ (W/m·K) | Failure mode | Optical behavior |
| --- | --- | --- | --- | --- | --- |
| **Алюминиевая банка** (`ALUMINUM_CAN`) | `0.0005 m³` (`0.5 л`) | `0.032 kg` / `0.45 mm` | `205` | **Перегрев (`OVERHEAT`)** at `410 °C` (`683.15 K`, thin-wall thermal softening/deformation) | Strictly **opaque** until cutaway mode |
| **Стеклянная банка** (`GLASS_JAR`) | `0.0012 m³` (`1.2 л`) | `0.240 kg` / `4.00 mm` | `0.92` | **Термошок (`THERMAL_SHOCK_SHATTER`)** (`36 MPa` limit; cracks → shatters) | **Translucent** — pulses visible through wall |
| **Стальная банка** (`STEEL_CAN`) | `0.0018 m³` (`1.8 л`) | `0.140 kg` / `0.90 mm` | `45` | **Перегрев (`OVERHEAT`)** at `900 °C` (`1173.15 K`, warp/oxidation limit) | Strictly **opaque** until cutaway mode (temper tint) |

### Three Lid / Neck Options (`JamJarParams.LidPreset`)
- **`STANDARD`**: `d = 0.018 m`, `L = 0.036 m`
- **`WIDE_THROAT`**: `d = 0.025 m`, `L = 0.030 m`
- **`LONG_NECK`**: `d = 0.014 m`, `L = 0.056 m`
- Sandbox unlocks continuous virtual sliders: $V \in [0.4, 2.4]\text{ L}$, $d \in [12, 30]\text{ mm}$, $L \in [20, 70]\text{ mm}$.

### Core Equations
1. **Helmholtz frequency**: $f_H = \frac{\sqrt{\gamma R_{\text{air}} T_g}}{2\pi}\sqrt{\frac{A}{V L_{\text{eff}}}}$, $L_{\text{eff}} = L + 0.85 d$.
2. **Neck momentum ODE**: $m_{\text{plug}}\frac{dv}{dt} = \Delta P \cdot A - \frac{1}{2}\rho_{\text{eff}} K_{\text{dir}} A |v|v - c_{\text{visc}} v$ (`K_out=1.05`, `K_in=1.45`).
3. **Flammability gate**: $\phi \in [0.55, 2.65]$ required for ignition; lean (`< 0.55`) records `LEAN_MISFIRE`, rich (`> 2.65`) deposits soot and records `RICH_FLOOD`.
4. **Delayed heat release**: first-order lag $\tau_{\text{mix}} = \text{clamp}(0.20 / f_H, 0.0008, 0.0045)$ modulated by intake velocity and phase gate (Rayleigh feedback), releasing $Q_{\text{chem}} = \dot{m}_{f,\text{burn}} \cdot \text{LHV} \cdot \eta_c(\phi)$.
5. **Wall heat transfer & failure**:
   - Convective + radiative inner flux → 1D conduction through wall → external convection + radiation.
   - Glass biaxial thermal shock stress: $\sigma_{\text{th}} = \frac{E\alpha|T_{w,\text{in}} - T_{w,\text{out}}|}{2(1-\nu)} k_{\text{geom}}$ (`k_geom=1.15`).
   - Metal vessels have high thermal conductivity (negligible $\Delta T_{\text{wall}}$) and instead fail via `OVERHEAT` when $T_{w,\text{in}} \ge T_{\text{limit}}$.
6. **Thrust (grams-force)**: $F_N = \rho_g A v^2 + \max(0, \Delta P) A$ on outflow; $F_{\text{gf}} = (F_N / 9.80665) \times 1000$.
   - **NO Mach diamonds** (subsonic exhaust).

### Measured Numerical Output (Exact Python Mirror of `jam_jar_sim.gd`, `throttle=0.45`, `t=2.8 s`, `dt=0.00025 s`)
| Vessel | Lid | Measured $f$ | Avg Thrust | Peak Thrust | $T_{w,\text{in}}$ | $\phi$ at 2.8 s |
| --- | --- | --- | --- | --- | --- | --- |
| `ALUMINUM` (`0.5 л`) | `LONG` | `154.7 Hz` | `7.27 gf` | `83.1 gf` | `135.4 °C` | `1.82` |
| `ALUMINUM` (`0.5 л`) | `STD` | `225.4 Hz` | `7.38 gf` | `61.8 gf` | `118.9 °C` | `2.06` |
| `ALUMINUM` (`0.5 л`) | `WIDE` | `307.7 Hz` | `10.04 gf` | `49.4 gf` | `104.2 °C` | `2.28` |
| `GLASS` (`1.2 л`) | `LONG` | `99.3 Hz` | `14.74 gf` | `147.5 gf` | `90.7 °C` | `1.54` |
| `GLASS` (`1.2 л`) | `STD` | `147.2 Hz` | `14.13 gf` | `187.7 gf` | `88.3 °C` | `1.83` |
| `GLASS` (`1.2 л`) | `WIDE` | `207.0 Hz` | `16.98 gf` | `171.3 gf` | `80.2 °C` | `2.05` |
| `STEEL` (`1.8 л`) | `LONG` | `81.6 Hz` | `13.29 gf` | `300.8 gf` | `123.2 °C` | `1.31` |
| `STEEL` (`1.8 л`) | `STD` | `124.7 Hz` | `15.90 gf` | `260.6 gf` | `155.6 °C` | `1.90` |
| `STEEL` (`1.8 л`) | `WIDE` | `173.9 Hz` | `23.65 gf` | `284.2 gf` | `159.6 °C` | `1.99` |

*Honest non-monotonic observation:* On `GLASS` at `t=2.8 s`, `LONG` (`14.74 gf`) briefly slightly exceeds `STD` (`14.13 gf`) because the narrower neck runs slightly closer to stoichiometric ($\phi=1.54$ vs `1.83`, higher $\eta_c$). We do **not** artificially force thrust to be monotonic with neck diameter; Helmholtz **frequency** strictly obeys `LONG < STD < WIDE` and `STEEL < GLASS < ALUMINUM`.

*Failure/timing verification (`throttle=0.45`, `fuel_charge=0.015 kg`):*
- `ALUMINUM STD` sustains `12.63 s`, reaches `241.7 °C` at `6 s` (passes Mission 1 `> 5 s`), then triggers **`OVERHEAT`** at `13.34 s` (`410 °C` softening limit).
- `ALUMINUM STD` at leaner `throttle=0.36` runs **hotter** (`308.8 °C` at `6 s`), overheating earlier at `8.66 s`.
- `GLASS STD` first cracks at `4.79 s`, shatters at `8.76 s` (`THERMAL_SHOCK_SHATTER`).
- `GLASS STD` lean (`throttle=0.10`): `0` ignitions, `LEAN_MISFIRE`, `< 0.5 gf`.
- `GLASS STD` rich (`throttle=0.96`, spark at `1.2 s`): `RICH_FLOOD`, `soot=0.48`, `0.00 s` stable run.
- `STEEL STD` fuel cut at `3.5 s`: clean `FLAMEOUT`/`LEAN_MISFIRE` extinguishment.
- Timestep convergence (`GLASS STD`, `3.0 s`): `dt=0.000125` → `145.8 Hz` / `14.09 gf`; `dt=0.00025` → `147.5 Hz` / `14.03 gf`; `dt=0.0005` → `155.2 Hz` / `13.47 gf`.

## Explicit Simplifications (All Recorded Honestly)
1. **0D lumped chamber** (uniform $T_g, P, \phi$ inside vessel; ignores spatial acoustic modes — sufficient for Helmholtz jar, **not** for Level 2 U-tube).
2. **Constant $\gamma = 1.38, c_p, c_v$** across gas temperatures and composition.
3. **Single-step ethanol-vapor chemistry** with empirical $\eta_c(\phi)$ and scalar radical pool for auto-relight (not detailed chemical kinetics).
4. **Empirical intake-coupled evaporation & mixing lag** (`vent_base`, `eq_phi = throttle * 3.60`, `tau_mix`); fuel vapor mixes instantaneously into the 0D volume.
5. **Axisymmetric thin-wall 2-node thermal model**; ignores bottom/lid conduction sinks, local hot spots, and residual glass manufacturing flaws.
6. **Aluminum `OVERHEAT` threshold set to `410 °C`** (representing thermal softening/deformation of thin-wall aluminum under cyclic pulse pressure rather than full liquid melting at `660 °C`).
7. **Steel `OVERHEAT` threshold set to `900 °C`** (representing creep/warping/severe oxidation limit).
8. **No `surge` / `overspeed` / `hot start`** on Level 1 (those belong to rotating turbomachinery in Levels 4–5).

---

## Planned Models for Levels 2–5 (Not Yet Implemented)
- **Level 2 (Lockwood-Hiller U-Tube Pulsejet):** 1D compressible FV/FD tube cells (`N ≈ 24–48`, CFL-checked), longitudinal quarter-/half-wave modes, directional aerovalving, both ends contributing thrust.
- **Level 3 (Valved Reed Pulsejet):** 1D tube coupled to 1-DOF damped spring-mass reed valve FSI, seating contact, flutter, and bending fatigue.
- **Level 4 (Turbocharger Gas Turbine):** Reduced-order Brayton cycle, compressor/turbine maps, dynamic spool inertia, oil-bearing friction, manifold lag, metal heat soak, cold vs hot starts.
- **Level 5 (Small Turbojet):** Brayton core + converging choked/unchoked nozzle, dynamic acceleration surge line, overtemperature, overspeed, flameout. (Shock cells only if nozzle pressure ratio actually exceeds critical `~1.89`.)

## Level 2 — Valveless U-Tube Pulsejet (1D Standing-Wave Reduced Model)
- **Discrete solver**: `UTubeSim` integrates `N = 20` staggered-grid cells (`SUBSTEPS_PER_DT = 4` at `dt = 0.00025 s`, CFL clamped `c_safe <= 0.72 * dx / dt_sub`) with smooth intake → combustor U-bend → flared tailpipe area profile.
- **Acoustic contrast vs Level 1**: Level 1 jam jar acts as a lumped Helmholtz resonator (`f ∝ √(A / (V·L_neck))`, one open end). Level 2 U-tube forms a half-wave (`λ/2`) open-open mode (`f ≈ c / (2·L_eff)`) with pressure nodes near **both** open ends and a pressure antinode inside the curved U-bend.
- **Python mirror check (`N=20, sub=4`)**: Short `0.85 m` → `172.2 Hz` / `107.9 gf`; Standard `1.15 m` → `137.6 Hz` / `90.9 gf`; Long `1.55 m` → `102.0 Hz` / `96.4 gf` (`+68.8%` shift, bend `~8.7 kPa` vs open ends `~0.73 kPa`); Lean `thr=0.14` (`φ=0.39`) fails misfire; Rich `thr=0.92` (`φ=2.54`) fails flood; Thin Al `thr=0.68` overheats at `410 °C` in `10.3 s`.
- **Known approximations / non-claims**: No 3D turbulence, no detailed finite-rate chemistry, no shock-capturing Riemann solver, empirical Rayleigh heat-release gate and friction constants. Intended purely for qualitative educational contrast.
