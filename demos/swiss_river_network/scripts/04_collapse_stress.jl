# 04_collapse_stress.jl -- Scale I: Robustness stress tests
#
# Sequential removal under 4 strategies, nrandom=50
# Produces: results/robustness_curves.csv, results/R50_summary.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Random
using Statistics

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")
mkpath(RES_DIR)

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

strategies = [
    RandomRemoval(),
    DegreeTargeted(),
    BetweennessTargeted(),
    KCoreTargeted(),
]

println("Running robustness stress tests on " *
        "$(length(food_webs)) food webs...")

rng = MersenneTwister(42)
all_curves = DataFrame()
r50_rows = []

for (idx, fw) in enumerate(food_webs)
    println("  [$idx/$(length(food_webs))] $(fw.site_name) " *
            "($(nspecies(fw)) species)...")

    curves = robustness_curve(
        fw, strategies; nrandom=50, rng=rng
    )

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
    end
end

CSV.write(joinpath(RES_DIR, "robustness_curves.csv"), all_curves)
r50_df = DataFrame(r50_rows)
CSV.write(joinpath(RES_DIR, "R50_summary.csv"), r50_df)

println("\nR50 summary statistics:")
for strat in ["random", "kcore", "degree", "betweenness"]
    vals = r50_df[r50_df.strategy .== strat, :R50]
    println("  $strat: mean=$(round(mean(vals), digits=3)), " *
            "std=$(round(std(vals), digits=3))")
end

println("\nResults saved to results/")
