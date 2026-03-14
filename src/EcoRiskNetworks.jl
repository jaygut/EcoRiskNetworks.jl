module EcoRiskNetworks

using Graphs
using SparseArrays
using LinearAlgebra
using DataFrames
using CSV
using XLSX
using DelimitedFiles
using Statistics
using Random
using SHA
using TOML

# Core types
include("types.jl")

# Modules
include("io.jl")
include("topology.jl")
include("robustness.jl")
include("spectral.jl")
include("connectivity.jl")
include("synthesis.jl")
include("dynamics.jl")

# Exports — Types
export FoodWeb, ConnectivityNetwork, SynthesisResult, CommunityJacobian
export RemovalStrategy, RandomRemoval, DegreeTargeted
export BetweennessTargeted, KCoreTargeted, EcologicalRemoval

# Exports — Type utilities
export nspecies, nlinks, nunits

# Exports — IO
export load_foodweb_from_dryad, load_connectivity_from_tnc
export load_connectivity_from_csv, load_connectivity_from_matrix
export verify_checksum, write_provenance

# Exports — Topology
export connectance, modularity_score, algebraic_connectivity
export kcore_decomposition, degree_summary, betweenness_summary
export trophic_level, trophic_pagerank

# Exports — Robustness
export sequential_removal, robustness_curve, collapse_threshold

# Exports — Spectral
export build_jacobian, solve_equilibrium_lv, parameterize_lv
export jacobian_eigenvalues, dominant_eigenvalue, is_stable
export spectral_trajectory, early_warning_signals

# Exports — Connectivity
export source_strength, sink_dependence, stepping_stone_value
export connectivity_role, node_removal_impact

# Exports — Synthesis
export fragility_index, centrality_index
export cross_scale_category, synthesis_table

# Exports — Dynamics
export bifurcation_sweep, cascade_extinction
export reactivity, reactivity_trajectory
export silent_catastrophe_sweep, spectral_sensitivity
export fishing_pressure_modifier, nutrient_loading_modifier

# Stub plot functions (overridden by Makie extension)
function plot_foodweb end
function plot_robustness end
function plot_spectral_trajectory end
function plot_connectivity_map end
function plot_synthesis_grid end

export plot_foodweb, plot_robustness, plot_spectral_trajectory
export plot_connectivity_map, plot_synthesis_grid

end # module
