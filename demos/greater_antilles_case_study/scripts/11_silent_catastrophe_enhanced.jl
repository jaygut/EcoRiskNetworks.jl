# 11_silent_catastrophe_enhanced.jl — Smooth parameter sweep with EWS comparison
#
# The paper's signature result: eigenvalue crosses zero while EWS remain flat
# Produces: results/silent_catastrophe_sweep.csv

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

println("Running enhanced silent catastrophe analysis...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in food_webs
    n = nspecies(fw)
    println("\n  $(fw.site_name):")

    A, r = parameterize_lv(fw; rng=rng)
    adj = Matrix(fw.adjacency)

    # Target top predators for fishing pressure sweep
    pred_count = [sum(adj[i, :]) for i in 1:n]
    prey_count = [sum(adj[:, i]) for i in 1:n]
    top_pred = findall(
        i -> prey_count[i] > 0 && pred_count[i] <= 2, 1:n
    )
    if isempty(top_pred)
        ratios = [(prey_count[i] + 1) / (pred_count[i] + 1)
                  for i in 1:n]
        top_pred = sortperm(ratios, rev=true)[1:min(5, n)]
    end

    modifier = fishing_pressure_modifier(top_pred)
    params = collect(0.0:0.02:2.0)

    println("    Sweeping fishing pressure ($(length(params)) steps)...")
    df = silent_catastrophe_sweep(fw, A, r, params;
        parameter_func=modifier,
        noise_amplitude=0.01,
        n_timeseries=200,
        rng=MersenneTwister(42 + hash(fw.site_name))
    )
    df.site .= fw.site_name

    # Find eigenvalue zero-crossing
    cross_idx = findfirst(df.dominant_eigenvalue_real .> 0)
    if cross_idx !== nothing
        println("    Eigenvalue crosses zero at p = " *
                "$(df.parameter[cross_idx])")
        # Check if EWS detected it
        ews_var_at_cross = df.ews_variance[cross_idx]
        ews_var_initial = df.ews_variance[1]
        ratio = ews_var_at_cross / max(ews_var_initial, 1e-10)
        println("    EWS variance ratio at crossing: " *
                "$(round(ratio, digits=2))x")
        if ratio < 5.0
            println("    → SILENT CATASTROPHE: eigenvalue crossed " *
                    "zero without strong EWS signal")
        end
    else
        println("    No eigenvalue zero-crossing in sweep range")
    end

    append!(all_results, df)
end

CSV.write(joinpath(RES_DIR, "silent_catastrophe_sweep.csv"),
    all_results)
println("\nResults saved to results/silent_catastrophe_sweep.csv")
