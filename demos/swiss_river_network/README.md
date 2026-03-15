# Swiss River Network Case Study

Multi-scale ecological risk assessment of Swiss river networks using
eDNA-derived food webs and dendritic connectivity.

## Data Sources

| Dataset | Citation | License |
|---------|----------|---------|
| RiverDNA | Blackman et al. 2022 | CC-BY-4.0 |
| eDITH-thur | Machler et al. 2020 | CC-BY-4.0 |

## Pipeline

```bash
# From this directory:
julia --project=. scripts/01_fetch_data.jl       # Download raw data
julia --project=. scripts/02_build_food_webs.jl   # Build food webs + connectivity
julia --project=. scripts/03_local_fingerprint.jl  # Scale I: structural metrics
julia --project=. scripts/04_collapse_stress.jl    # Scale I: robustness
julia --project=. scripts/05_spectral_tipping.jl   # Scale I: spectral analysis
julia --project=. scripts/06_regional_connectivity.jl # Scale II: connectivity roles
julia --project=. scripts/07_cross_scale_synthesis.jl # Scale III: synthesis
julia --project=. scripts/08_make_figures.jl       # Generate all figures
julia --project=. scripts/09_bifurcation.jl        # Bifurcation sweep
julia --project=. scripts/10_cascades.jl           # Cascade extinction
julia --project=. scripts/11_silent_catastrophe_enhanced.jl # Silent catastrophe
julia --project=. scripts/12_reactivity.jl         # Reactivity analysis
julia --project=. scripts/13_sensitivity.jl        # Monte Carlo sensitivity
python3 scripts/14_generate_brief.py               # Executive brief (.docx)
```

## Key Differences from Caribbean Case Study

- **Real connectivity**: Dendritic river network (not synthetic)
- **Distinct food webs**: ~50-69 eDNA-derived webs (not 3 from one dataset)
- **Freshwater ecosystem**: River invertebrates (not marine reef guilds)
- **Eutrophication stressor**: `nutrient_loading_modifier` (not fishing pressure)
- **Statistical power**: N>>5 sites enables proper z-scored fragility
