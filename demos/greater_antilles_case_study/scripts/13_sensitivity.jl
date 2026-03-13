# 13_sensitivity.jl — Monte Carlo sensitivity envelopes
#
# Perturb interaction coefficients and compute confidence intervals
# Produces: results/spectral_sensitivity.csv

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

println("Running Monte Carlo sensitivity analysis...")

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

    println("    Running $(100) Monte Carlo samples...")
    df = spectral_sensitivity(
        fw_sub, A_sub, r_sub, removal_order;
        n_samples=100,
        perturbation=0.1,
        rng=MersenneTwister(42 + hash(fw.site_name))
    )
    df.site .= fw.site_name

    # Report envelope width
    mean_width = mean(df.eigenvalue_q95 .- df.eigenvalue_q05)
    println("    Mean 90%% CI width: $(round(mean_width, digits=4))")

    append!(all_results, df)
end

CSV.write(joinpath(RES_DIR, "spectral_sensitivity.csv"),
    all_results)
println("\nResults saved to results/spectral_sensitivity.csv")
