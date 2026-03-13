# 07_cross_scale_synthesis.jl — Scale III: Cross-scale synthesis
#
# Experiment 5: Combine local fragility with regional centrality
# Produces: results/synthesis_table.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")

mkpath(RES_DIR)

# --- Load data ---

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")
cn = load(joinpath(PROC_DIR, "connectivity.jld2"), "connectivity")
site_to_unit = load(joinpath(PROC_DIR, "connectivity.jld2"), "site_to_unit")

println("Cross-scale synthesis...")
println("  $(length(food_webs)) food webs × $(nunits(cn)) connectivity units")
println("  Site-to-unit mapping: $site_to_unit")

# --- Run synthesis ---

results = synthesis_table(food_webs, cn, site_to_unit)

# --- Display results ---

println("\n  Synthesis Results:")
println("  " * "-"^70)
for r in results
    println("  $(rpad(r.unit_id, 12)) " *
            "fragility=$(rpad(round(r.fragility, digits=3), 8)) " *
            "centrality=$(rpad(round(r.centrality, digits=3), 8)) " *
            "→ $(r.category)")
end

# --- Save as DataFrame ---

synth_df = DataFrame(
    unit_id = [r.unit_id for r in results],
    site = [fw.site_name for fw in food_webs if haskey(site_to_unit, fw.site_name)],
    fragility = [round(r.fragility, digits=4) for r in results],
    centrality = [round(r.centrality, digits=4) for r in results],
    category = [string(r.category) for r in results],
)

# Add component metrics
for key in sort(collect(keys(results[1].metrics)))
    synth_df[!, key] = [round(r.metrics[key], digits=4) for r in results]
end

CSV.write(joinpath(RES_DIR, "synthesis_table.csv"), synth_df)

# --- Category summary ---

println("\n  Category distribution:")
for cat in [:fragile_central, :fragile_peripheral, :robust_central, :robust_peripheral]
    n = count(r -> r.category == cat, results)
    if n > 0
        println("    $cat: $n")
    end
end

println("\nResults saved to results/synthesis_table.csv")
println("\nPhase 6 complete.")
