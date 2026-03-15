using EcoRiskNetworks
using JLD2
using DataFrames
using CSV

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")
mkpath(RES_DIR)

food_webs = load(
    joinpath(PROC_DIR, "food_webs.jld2"), "food_webs"
)
cn = load(
    joinpath(PROC_DIR, "connectivity.jld2"), "connectivity"
)
site_to_unit = load(
    joinpath(PROC_DIR, "connectivity.jld2"), "site_to_unit"
)

println("Cross-scale synthesis...")
println("  $(length(food_webs)) food webs x " *
        "$(nunits(cn)) connectivity units")

# Load precomputed R50 from script 04
r50_df = CSV.read(
    joinpath(RES_DIR, "R50_summary.csv"), DataFrame
)
r50_random = filter(:strategy => ==("random"), r50_df)
precomputed_r50 = Dict{String,Float64}(
    String(row.site) => Float64(row.R50)
    for row in eachrow(r50_random)
)

results = synthesis_table(food_webs, cn, site_to_unit;
    precomputed_r50=precomputed_r50)

println("\n  Synthesis Results ($(length(results)) sites):")
for r in results
    println("  $(rpad(r.unit_id, 20)) " *
            "frag=$(rpad(round(r.fragility, digits=3), 8)) " *
            "cent=$(rpad(round(r.centrality, digits=3), 8)) " *
            "-> $(r.category)")
end

# Map results back to original site names for river ID
matched_fws = filter(
    fw -> haskey(site_to_unit, fw.site_name), food_webs
)
synth_df = DataFrame(
    unit_id = [r.unit_id for r in results],
    site = [fw.site_name for fw in matched_fws],
    fragility = [
        round(r.fragility, digits=4) for r in results
    ],
    centrality = [
        round(r.centrality, digits=4) for r in results
    ],
    category = [string(r.category) for r in results],
)

for key in sort(collect(keys(results[1].metrics)))
    synth_df[!, key] = [
        round(r.metrics[key], digits=4) for r in results
    ]
end

CSV.write(joinpath(RES_DIR, "synthesis_table.csv"), synth_df)

# Category summary
println("\n  Category distribution:")
for cat in [:fragile_central, :fragile_peripheral,
            :robust_central, :robust_peripheral]
    n = count(r -> r.category == cat, results)
    n > 0 && println("    $cat: $n")
end

println("\nResults saved to results/synthesis_table.csv")
