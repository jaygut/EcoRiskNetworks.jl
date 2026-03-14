# Greater Antilles Case Study

Caribbean reef ecosystem analysis demonstrating multi-scale ecological risk assessment.

The package test suite includes 220 tests covering all analytical modules.

### Scientific methodology upgrades

- Multivariate Ornstein-Uhlenbeck early warning signals (N-dimensional, not scalar)
- Thermodynamic Monte Carlo sensitivity (preserves conversion efficiency constraints)
- Cascade extinction metric (`:cascade_extinction`) integrated into robustness curves
- Rank-based normalization for connectivity metrics
- Min-sites guard for fragility z-scoring (rank-percentile fallback when N<5)
- Trophic level and trophic PageRank structural metrics

## Data Sources

1. **Dryad food webs** (DOI: 10.5061/dryad.c213h) — Cayman, Cuba, Jamaica reef food webs (265 guilds each)
2. **TNC reef connectivity** — 423-unit Caribbean larval dispersal network (fallback: 46-unit synthetic with realistic coordinates)

## Running

```bash
cd demos/greater_antilles_case_study

# Phase 1: Data acquisition — downloads Dryad food web data
julia --project=. scripts/01_fetch_data.jl

# Phase 2: Data processing — builds food webs and synthetic connectivity (46 units)
julia --project=. scripts/02_build_food_webs.jl

# Phase 3: Local analysis (Scale I) — structural metrics, robustness, spectral stability
julia --project=. scripts/03_local_fingerprint.jl
julia --project=. scripts/04_collapse_stress.jl
julia --project=. scripts/05_spectral_tipping.jl

# Phase 4: Regional analysis (Scale II) — source/sink/stepping-stone roles
julia --project=. scripts/06_regional_connectivity.jl

# Phase 5: Cross-scale synthesis (Scale III) — fragility x centrality classification
julia --project=. scripts/07_cross_scale_synthesis.jl

# Phase 6: Dynamic simulations — bifurcation, cascades, EWS, reactivity, sensitivity
julia --project=. scripts/09_bifurcation.jl
julia --project=. scripts/10_cascades.jl
julia --project=. scripts/11_silent_catastrophe_enhanced.jl
julia --project=. scripts/12_reactivity.jl
julia --project=. scripts/13_sensitivity.jl

# Phase 7: Visualization — 11 publication figures (PNG + PDF)
julia --project=. scripts/08_make_figures.jl

# Phase 8: Executive brief — generates .docx report
python3 scripts/14_generate_brief.py
```

## Outputs

- `results/` — CSV files with all quantitative results
- `figures/` — 11 publication-quality figures (PNG + PDF)
- `results/executive_brief.docx` — Professional executive brief (20-30 pages)
