# EcoRiskNetworks.jl

Multi-scale ecological network risk analysis for nature-related financial risk assessment.

## Overview

EcoRiskNetworks.jl provides tools for analyzing ecological networks at three scales:

1. **Local trophic structure** — food web topology, robustness under species removal, spectral stability analysis
2. **Regional connectivity** — source/sink/stepping-stone classification of habitat units in dispersal networks
3. **Cross-scale synthesis** — combining local fragility with regional centrality to identify systemically important ecosystems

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

# Robustness analysis
curves = robustness_curve(fw, [RandomRemoval(), DegreeTargeted(), BetweennessTargeted()])

# Regional connectivity
cn = load_connectivity_from_tnc("reef_connectivity.zip")
roles = connectivity_role(cn)

# Cross-scale synthesis
results = synthesis_table([fw], cn, site_to_unit_mapping)
```

## Case Study

See `demos/greater_antilles_case_study/` for a manuscript-grade analysis of Caribbean reef ecosystems demonstrating that systemic ecological risk emerges from the interaction between local trophic structure and regional connectivity position.

## License

MIT
