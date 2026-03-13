# Greater Antilles Case Study

Caribbean reef ecosystem analysis demonstrating multi-scale ecological risk assessment.

## Data Sources

1. **Dryad food webs** (DOI: 10.5061/dryad.c213h) — Cayman, Cuba, Jamaica reef food webs
2. **TNC reef connectivity** — 423-unit Caribbean larval dispersal network

## Running

```bash
cd demos/greater_antilles_case_study
julia --project=. scripts/01_fetch_data.jl
julia --project=. scripts/02_build_food_webs.jl
julia --project=. scripts/03_local_fingerprint.jl
julia --project=. scripts/04_collapse_stress.jl
julia --project=. scripts/05_spectral_tipping.jl
julia --project=. scripts/06_regional_connectivity.jl
julia --project=. scripts/07_cross_scale_synthesis.jl
julia --project=. scripts/08_make_figures.jl
```
