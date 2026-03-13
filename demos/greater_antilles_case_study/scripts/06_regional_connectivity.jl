# 06_regional_connectivity.jl — Scale II: Regional connectivity analysis
#
# Experiment 4: Source/sink/stepping-stone classification
# Produces: results/connectivity_roles.csv, results/connectivity_metrics.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")

mkpath(RES_DIR)

# --- Load data ---

cn = load(joinpath(PROC_DIR, "connectivity.jld2"), "connectivity")

println("Analyzing regional connectivity...")
println("  $(nunits(cn)) reef units")

# --- Compute metrics ---

src_vals = source_strength(cn)
snk_vals = sink_dependence(cn)
ss_vals = stepping_stone_value(cn)
roles = connectivity_role(cn;
    source_threshold=0.3,
    sink_threshold=0.3,
    stepping_stone_threshold=0.3
)

# --- Build results table ---

metrics_df = DataFrame(
    unit_id = cn.unit_ids,
    longitude = cn.coordinates[:, 1],
    latitude = cn.coordinates[:, 2],
    source_strength = round.(src_vals, digits=4),
    sink_dependence = round.(snk_vals, digits=4),
    stepping_stone = round.(ss_vals, digits=4),
    role = string.(roles)
)

# Sort by stepping stone value
sort!(metrics_df, :stepping_stone, rev=true)

CSV.write(joinpath(RES_DIR, "connectivity_metrics.csv"), metrics_df)

# --- Role summary ---

role_counts = combine(groupby(metrics_df, :role), nrow => :count)
sort!(role_counts, :count, rev=true)
CSV.write(joinpath(RES_DIR, "connectivity_roles.csv"), role_counts)

println("\nConnectivity role distribution:")
for row in eachrow(role_counts)
    println("  $(row.role): $(row.count)")
end

# --- Node removal impact ---

println("\nTop 5 units by removal impact:")
impacts = [(unit_id=cn.unit_ids[i],
            impact=round(node_removal_impact(cn, i), digits=4))
           for i in 1:nunits(cn)]
sort!(impacts, by=x->x.impact, rev=true)
for (i, imp) in enumerate(impacts[1:min(5, end)])
    println("  $i. $(imp.unit_id): $(imp.impact)")
end

println("\nResults saved:")
println("  results/connectivity_metrics.csv")
println("  results/connectivity_roles.csv")
println("\nPhase 5 complete.")
