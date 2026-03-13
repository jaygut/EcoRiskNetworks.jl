# 12_reactivity.jl — Reactivity vs stability analysis
#
# Track reactivity alongside dominant eigenvalue through removal
# Highlights "stable but reactive" zone
# Produces: results/reactivity_trajectories.csv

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

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

println("Running reactivity analysis...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in food_webs
    n = nspecies(fw)
    println("\n  $(fw.site_name):")

    A, r = parameterize_lv(fw; rng=rng)
    adj = Matrix(fw.adjacency)

    # Use top 30 species subset
    total_degree = [sum(adj[i, :]) + sum(adj[:, i]) for i in 1:n]
    top_idx = sortperm(total_degree, rev=true)[1:min(30, n)]
    sort!(top_idx)

    A_sub = A[top_idx, top_idx]
    r_sub = r[top_idx]
    adj_sub = adj[top_idx, top_idx]
    names_sub = fw.species_names[top_idx]
    fw_sub = FoodWeb(adj_sub, names_sub; site_name=fw.site_name)

    # Removal by ascending abundance
    result = solve_equilibrium_lv(
        A_sub, r_sub; enforce_feasibility=true
    )
    removal_order = sortperm(abs.(result.equilibrium))

    println("    Computing reactivity trajectory...")
    df = reactivity_trajectory(
        fw_sub, A_sub, r_sub, removal_order;
        enforce_feasibility=true
    )
    df.site .= fw.site_name

    # Count "stable but reactive" steps
    stable_reactive = count(
        i -> df.dominant_eigenvalue_real[i] < 0 &&
             df.reactivity[i] > 0,
        1:nrow(df)
    )
    println("    Stable-but-reactive steps: $stable_reactive / " *
            "$(nrow(df))")

    append!(all_results, df)
end

CSV.write(joinpath(RES_DIR, "reactivity_trajectories.csv"),
    all_results)
println("\nResults saved to results/reactivity_trajectories.csv")
