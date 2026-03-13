# 04_collapse_stress.jl — Scale I: Robustness stress tests
#
# Experiment 2: Sequential removal under 5 strategies
# Produces: results/robustness_curves.csv, results/R50_summary.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Random

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")

mkpath(RES_DIR)

# --- Load data ---

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

# --- Robustness experiments ---

strategies = [
    RandomRemoval(),
    DegreeTargeted(),
    BetweennessTargeted(),
    KCoreTargeted(),
]

println("Running robustness stress tests...")
println("  (This may take a minute for betweenness-targeted on 265-species webs)")

all_curves = DataFrame()
r50_rows = []

rng = MersenneTwister(42)

for fw in food_webs
    println("\n  $(fw.site_name):")

    curves = robustness_curve(fw, strategies; nrandom=50, rng=rng)

    for (sname, curve) in curves
        curve.site .= fw.site_name
        curve.strategy .= sname
        append!(all_curves, curve)

        r50 = collapse_threshold(curve)
        push!(r50_rows, (
            site = fw.site_name,
            strategy = sname,
            R50 = round(r50, digits=4)
        ))
        println("    $sname: R₅₀ = $(round(r50, digits=4))")
    end
end

# Save results
CSV.write(joinpath(RES_DIR, "robustness_curves.csv"), all_curves)
r50_df = DataFrame(r50_rows)
CSV.write(joinpath(RES_DIR, "R50_summary.csv"), r50_df)

println("\nResults saved:")
println("  results/robustness_curves.csv")
println("  results/R50_summary.csv")
println("\nPhase 3 (robustness) complete.")
