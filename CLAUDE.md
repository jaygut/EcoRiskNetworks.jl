# EcoRiskNetworks.jl — Development Guide

## Build & Test Commands
```bash
# Load package
julia --project=. -e 'using Pkg; Pkg.instantiate(); using EcoRiskNetworks'

# Run tests
julia --project=. -e 'using Pkg; Pkg.test()'

# Build docs
julia --project=docs docs/make.jl

# Run demo (from repo root)
cd demos/greater_antilles_case_study
julia --project=. scripts/01_fetch_data.jl

# Generate executive brief
python3 scripts/14_generate_brief.py
```

## Code Style
- 4-space indentation
- `snake_case` for functions and variables
- `PascalCase` for types
- Docstrings on all exported functions (Julia docstring convention)
- Keep lines under 92 characters where practical

## Architecture
- **Two identities**: Reusable package (`src/`) vs manuscript demo (`demos/`)
- **No manuscript-specific logic in `src/`** — the package API must be general-purpose
- **Three analytical scales**: local trophic (Scale I), regional connectivity (Scale II), cross-scale synthesis (Scale III)

## Source Modules
- `src/types.jl` — Core types: FoodWeb, ConnectivityNetwork, SynthesisResult, CommunityJacobian
- `src/io.jl` — Data loading (Dryad, TNC, CSV, matrix formats)
- `src/topology.jl` — Structural metrics (connectance, modularity, k-core, degree, betweenness, trophic_level, trophic_pagerank)
- `src/robustness.jl` — Sequential removal experiments with multiple strategies, `:cascade_extinction` metric
- `src/spectral.jl` — Jacobian analysis, LV equilibrium (with feasibility enforcement), eigenvalue stability, parameterize_lv
- `src/connectivity.jl` — Source/sink/stepping-stone metrics and role classification (rank-based normalization)
- `src/synthesis.jl` — Cross-scale synthesis with z-scored fragility index (min-sites guard, rank-percentile fallback when N<5)
- `src/dynamics.jl` — Bifurcation sweeps, cascade extinction, reactivity, silent catastrophe sweeps (multivariate OU EWS), thermodynamic Monte Carlo sensitivity (preserves conversion efficiency)

## Demo Scripts (demos/greater_antilles_case_study/scripts/)
- `01_fetch_data.jl` — Download Dryad food web data
- `02_build_food_webs.jl` — Parse food webs + build realistic synthetic connectivity (46 units)
- `03_local_fingerprint.jl` — Compute structural metrics
- `04_collapse_stress.jl` — Robustness analysis (4 strategies, R₅₀)
- `05_spectral_tipping.jl` — Spectral trajectory with literature-grounded LV parameterization
- `06_regional_connectivity.jl` — Source/sink/stepping-stone roles (quantile-based thresholds)
- `07_cross_scale_synthesis.jl` — Fragility × centrality classification
- `08_make_figures.jl` — Generate 11 publication-quality figures
- `09_bifurcation.jl` — Bifurcation sweep + hysteresis detection
- `10_cascades.jl` — Cascade extinction analysis (degree vs betweenness targeting)
- `11_silent_catastrophe_enhanced.jl` — Smooth parameter sweep with EWS comparison
- `12_reactivity.jl` — Reactivity vs stability analysis
- `13_sensitivity.jl` — Monte Carlo sensitivity envelopes
- `14_generate_brief.py` — Executive brief (.docx) generation via python-docx

## Mathematical Corrections (applied)
- Fragility index z-scoring: multi-site method standardizes metrics before weighting
- Modularity weight: -1 (higher modularity buffers cascades, reduces fragility)
- Feasibility enforcement: iterative removal of species with negative equilibrium abundances
- R₅₀ computation: uses nrandom=50 replicates (not 1)
- Multivariate EWS: N-dimensional Ornstein-Uhlenbeck process (not scalar) for silent catastrophe detection
- Thermodynamic MC: Monte Carlo perturbations preserve conversion efficiency constraints
- Cascade model: `:cascade_extinction` metric integrated into robustness framework
- Rank normalization: connectivity metrics use rank-based normalization for robustness to outliers
- Min-sites guard: fragility z-scoring falls back to rank-percentile when N<5 sites

## AGPL Warning
- `EcologicalNetworksDynamics.jl` is AGPL-licensed
- It must ONLY appear in `demos/greater_antilles_case_study/Project.toml`
- NEVER add it to the main `Project.toml` — this would contaminate the MIT license

## Key Dependencies
- `Graphs.jl` — graph algorithms
- `DataFrames.jl` — tabular results
- `CSV.jl`, `XLSX.jl` — data parsing
- `CairoMakie.jl` — visualization (optional, via extension)
- `GraphMakie.jl`, `NetworkLayout.jl` — food web diagram layout (demo-only)

## Data
- Dryad food webs (DOI: 10.5061/dryad.c213h) — 3 Caribbean sites
- TNC reef connectivity — 423-unit Caribbean network
- Raw data goes in `demos/.../data/raw/` (gitignored)
- Processed data goes in `demos/.../data/processed/` (gitignored)
