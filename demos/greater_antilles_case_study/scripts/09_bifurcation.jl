# 09_bifurcation.jl — Bifurcation sweep + hysteresis
#
# Sweep fishing pressure on top-predator guilds; show fold bifurcation
# Produces: results/bifurcation_sweep.csv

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

println("Running bifurcation analysis...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in food_webs
    n = nspecies(fw)
    println("\n  $(fw.site_name):")

    A, r = parameterize_lv(fw; rng=rng)
    adj = Matrix(fw.adjacency)

    # Identify top predators (species that eat others but are
    # not eaten, or have few predators)
    pred_count = [sum(adj[i, :]) for i in 1:n]  # who eats i
    prey_count = [sum(adj[:, i]) for i in 1:n]  # what i eats

    # Top predators: have prey but few/no predators
    top_pred_idx = findall(
        i -> prey_count[i] > 0 && pred_count[i] <= 2, 1:n
    )
    if isempty(top_pred_idx)
        # Fallback: species with highest prey-to-predator ratio
        ratios = [(prey_count[i] + 1) / (pred_count[i] + 1)
                  for i in 1:n]
        top_pred_idx = sortperm(ratios, rev=true)[1:min(5, n)]
    end
    println("    Top predator guild: $(length(top_pred_idx)) species")

    # Forward sweep: increasing fishing pressure
    modifier = fishing_pressure_modifier(top_pred_idx)
    forward_params = collect(0.0:0.05:2.0)

    df_fwd = bifurcation_sweep(fw, A, r, forward_params;
        parameter_func=modifier, enforce_feasibility=true)
    df_fwd.sweep .= "forward"
    df_fwd.site .= fw.site_name

    # Backward sweep for hysteresis detection
    backward_params = reverse(forward_params)
    df_bwd = bifurcation_sweep(fw, A, r, backward_params;
        parameter_func=modifier, enforce_feasibility=true)
    df_bwd.sweep .= "backward"
    df_bwd.site .= fw.site_name

    append!(all_results, df_fwd)
    append!(all_results, df_bwd)

    # Summarize: total biomass at each parameter
    fwd_summary = combine(
        groupby(df_fwd, :parameter),
        :total_biomass => first => :total_biomass,
        :is_stable => first => :is_stable
    )
    # Find stability transition
    transition = findfirst(!identity, fwd_summary.is_stable)
    if transition !== nothing
        println("    Stability lost at fishing pressure = " *
                "$(fwd_summary.parameter[transition])")
    else
        println("    System remains stable throughout sweep")
    end
end

CSV.write(joinpath(RES_DIR, "bifurcation_sweep.csv"), all_results)
println("\nResults saved to results/bifurcation_sweep.csv")
