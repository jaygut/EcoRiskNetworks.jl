# 05_spectral_tipping.jl — Scale I: Spectral dynamics and silent catastrophe
#
# Experiment 3: Track Jacobian eigenvalues through species removal
# Uses literature-grounded LV parameterization (Yodzis & Innes 1992)
# Demonstrates: eigenvalue crosses zero (instability) before EWS triggers
# Produces: results/spectral_trajectories.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Random
using LinearAlgebra
using Statistics

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")

mkpath(RES_DIR)

# --- Load data ---

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

# --- Build Lotka-Volterra parameters ---

println("Running spectral tipping point analysis...")

rng = MersenneTwister(42)

all_trajectories = DataFrame()

for fw in food_webs
    n = nspecies(fw)
    println("\n  $(fw.site_name) ($n species):")

    # Use literature-grounded parameterization
    A, r = parameterize_lv(fw;
        attack_rate=0.5,
        conversion_efficiency=0.45,
        self_regulation=-1.0,
        basal_growth=1.0,
        rng=rng
    )

    # Compute equilibrium with feasibility enforcement
    println("    Computing LV equilibrium (feasibility enforced)...")
    result = solve_equilibrium_lv(A, r; enforce_feasibility=true)
    xstar = result.equilibrium
    n_feasible = length(result.surviving)
    println("    Feasible species: $n_feasible / $n")

    # Use only a subset for tractable spectral analysis
    # Take the top 30 most-connected species from surviving set
    adj = Matrix(fw.adjacency)
    total_degree = [sum(adj[i, :]) + sum(adj[:, i]) for i in 1:n]
    # Prefer surviving species
    surviving_set = Set(result.surviving)
    candidates = sort(
        filter(i -> i in surviving_set, 1:n),
        by = i -> total_degree[i], rev=true
    )
    top_idx = candidates[1:min(30, length(candidates))]
    sort!(top_idx)

    A_sub = A[top_idx, top_idx]
    r_sub = r[top_idx]

    # Create sub-food-web
    adj_sub = adj[top_idx, top_idx]
    names_sub = fw.species_names[top_idx]
    fw_sub = FoodWeb(adj_sub, names_sub; site_name=fw.site_name)

    # Removal sequence: remove by ascending equilibrium abundance
    result_sub = solve_equilibrium_lv(
        A_sub, r_sub; enforce_feasibility=true
    )
    xstar_sub = result_sub.equilibrium
    removal_order = sortperm(abs.(xstar_sub))

    println("    Computing spectral trajectory " *
            "($(length(top_idx)) species)...")
    traj = spectral_trajectory(
        fw_sub, A_sub, r_sub, removal_order;
        enforce_feasibility=true
    )
    traj.site .= fw.site_name

    # Find zero-crossing
    cross_idx = findfirst(traj.dominant_eigenvalue_real .> 0)
    if cross_idx !== nothing
        println("    Zero-crossing at step $(traj.step[cross_idx]) " *
                "($(traj.species_removed[cross_idx]) removed)")
    else
        println("    No zero-crossing detected")
    end

    append!(all_trajectories, traj)
end

CSV.write(joinpath(RES_DIR, "spectral_trajectories.csv"),
    all_trajectories)
println("\nResults saved to results/spectral_trajectories.csv")
println("\nPhase 4 complete.")
