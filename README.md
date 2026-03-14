# EcoRiskNetworks.jl

Multi-scale ecological network risk analysis for nature-related financial risk assessment.

## Overview

EcoRiskNetworks.jl provides tools for analyzing ecological networks at three scales:

1. **Local trophic structure** — food web topology, robustness under species removal, spectral stability analysis
2. **Regional connectivity** — source/sink/stepping-stone classification of habitat units in dispersal networks
3. **Cross-scale synthesis** — combining local fragility with regional centrality to identify systemically important ecosystems

Additionally, the package includes **dynamic simulation** capabilities:
- Bifurcation sweeps (fold bifurcation, hysteresis detection)
- Cascade extinction analysis (with `:cascade_extinction` metric for robustness curves)
- Reactivity (transient amplification) assessment
- Silent catastrophe detection (multivariate Ornstein-Uhlenbeck EWS, N-dimensional)
- Thermodynamic Monte Carlo sensitivity (preserves conversion efficiency constraints)

## Installation

```julia
using Pkg
Pkg.add(url="https://github.com/jaygut/EcoRiskNetworks.jl")
```

## Quick Start

```julia
using EcoRiskNetworks

# Load a food web
fw = load_foodweb_from_dryad("guild_table.xlsx", "adjacency.dat"; site_name="Example")

# Compute structural metrics
connectance(fw)
modularity_score(fw)
kcore_decomposition(fw)
trophic_level(fw)
trophic_pagerank(fw)

# Robustness analysis (supports :cascade_extinction metric)
curves = robustness_curve(fw, [RandomRemoval(), DegreeTargeted(), BetweennessTargeted()])

# Literature-grounded LV parameterization
A, r = parameterize_lv(fw)

# Dynamic simulations
modifier = fishing_pressure_modifier(top_predator_indices)
bif = bifurcation_sweep(fw, A, r, 0.0:0.1:2.0; parameter_func=modifier)
cascades = cascade_extinction(fw, A, r, removal_targets)

# Regional connectivity (rank-based normalization)
cn = load_connectivity_from_tnc("reef_connectivity.zip")
roles = connectivity_role(cn)

# Cross-scale synthesis (min-sites guard, rank-percentile fallback when N<5)
results = synthesis_table([fw], cn, site_to_unit_mapping)
```

## Case Study

See `demos/greater_antilles_case_study/` for a manuscript-grade analysis of Caribbean reef ecosystems producing 11 publication-quality figures and a professional executive brief (.docx). The analysis demonstrates that systemic ecological risk emerges from the interaction between local trophic structure and regional connectivity position — the "silent catastrophe" where spectral instability precedes detectable early warning signals.

## License

MIT
