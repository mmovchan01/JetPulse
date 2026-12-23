class_name SimConstants
extends RefCounted

## Physical constants in SI units for JetPulse thermodynamic simulations.

const R_AIR: float = 287.05            # J / (kg * K)
const GAMMA_AIR: float = 1.38        # effective ratio for warm combustion mixture
const CP_AIR: float = R_AIR * GAMMA_AIR / (GAMMA_AIR - 1.0)
const CV_AIR: float = CP_AIR - R_AIR

const ATM_PRESSURE_PA: float = 101325.0
const AMBIENT_TEMP_K: float = 293.15
const AMBIENT_DENSITY_KG_M3: float = ATM_PRESSURE_PA / (R_AIR * AMBIENT_TEMP_K)

const GRAVITY_M_S2: float = 9.80665
const STEFAN_BOLTZMANN: float = 5.670374e-8

# Ethanol-like vapor fuel educational parameters
const FUEL_LHV_J_KG: float = 26.8e6
const STOICH_AFR: float = 9.0
const O2_MASS_FRAC_AIR: float = 0.2314

# Flammability equivalence ratio limits
const PHI_LEAN_LIMIT: float = 0.55
const PHI_RICH_LIMIT: float = 2.65
const PHI_OPTIMAL_LOW: float = 0.85
const PHI_OPTIMAL_HIGH: float = 1.35

# Fixed simulation substep (4 kHz for ~90-220 Hz Helmholtz oscillations)
const DEFAULT_FIXED_DT_S: float = 0.00025
const MAX_FRAME_DT_S: float = 0.05
const MAX_SUBSTEPS_PER_FRAME: int = 240
