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

## AGPL Warning
- `EcologicalNetworksDynamics.jl` is AGPL-licensed
- It must ONLY appear in `demos/greater_antilles_case_study/Project.toml`
- NEVER add it to the main `Project.toml` — this would contaminate the MIT license

## Key Dependencies
- `Graphs.jl` — graph algorithms
- `DataFrames.jl` — tabular results
- `CSV.jl`, `XLSX.jl` — data parsing
- `CairoMakie.jl` — visualization (optional, via extension)

## Data
- Dryad food webs (DOI: 10.5061/dryad.c213h) — 3 Caribbean sites
- TNC reef connectivity — 423-unit Caribbean network
- Raw data goes in `demos/.../data/raw/` (gitignored)
- Processed data goes in `demos/.../data/processed/` (gitignored)
