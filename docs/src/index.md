# EcoRiskNetworks.jl

Multi-scale ecological network risk analysis.

## Overview

EcoRiskNetworks.jl analyzes ecological networks at three scales:

1. **Local trophic structure** — food web topology, robustness, spectral stability
2. **Regional connectivity** — source/sink/stepping-stone classification
3. **Cross-scale synthesis** — local fragility × regional centrality → systemic risk

## Dynamic Simulations

The package includes simulation tools for exploring nonlinear ecological dynamics:

- **Bifurcation sweeps** — track equilibria and stability through parameter changes (e.g., fishing pressure)
- **Cascade extinctions** — simulate secondary extinctions triggered by species removal
- **Reactivity analysis** — detect transient amplification in stable systems
- **Silent catastrophe detection** — compare spectral stability with early warning signals
- **Monte Carlo sensitivity** — confidence intervals for spectral trajectories under parameter uncertainty

## Installation

```julia
using Pkg
Pkg.add(url="https://github.com/jaygut/EcoRiskNetworks.jl")
```

## Modules

| Module | Description |
|--------|-------------|
| `types.jl` | Core types: FoodWeb, ConnectivityNetwork, SynthesisResult, CommunityJacobian |
| `io.jl` | Data loading (Dryad, TNC, CSV, matrix) |
| `topology.jl` | Structural metrics (connectance, modularity, k-core) |
| `robustness.jl` | Sequential removal experiments |
| `spectral.jl` | Jacobian analysis, LV equilibrium, parameterization |
| `connectivity.jl` | Source/sink/stepping-stone metrics |
| `synthesis.jl` | Cross-scale synthesis with z-scored fragility |
| `dynamics.jl` | Bifurcation, cascade, reactivity, sensitivity |
