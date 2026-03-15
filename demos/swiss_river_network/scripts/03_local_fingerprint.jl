# 03_local_fingerprint.jl -- Scale I: Local structural profiles
#
# Compute topology metrics for all food webs
# Produces: results/local_metrics.csv, results/kcore_composition.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Statistics

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")
mkpath(RES_DIR)

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

println("Computing local structural profiles...")
println("  $(length(food_webs)) food webs")

metrics_rows = []
for fw in food_webs
    c = connectance(fw)
    mod_result = modularity_score(fw)
    ac = algebraic_connectivity(fw)
    shells = kcore_decomposition(fw)
    ds = degree_summary(fw)
    bs = betweenness_summary(fw)
    tl = trophic_level(fw)
    tpr = trophic_pagerank(fw)

    max_k = maximum(keys(shells))
    n_shells = length(shells)

    row = (
        site = fw.site_name,
        n_species = nspecies(fw),
        n_links = nlinks(fw),
        connectance = round(c, digits=4),
        modularity = round(mod_result.modularity, digits=4),
        algebraic_connectivity = round(ac, digits=4),
        max_kcore = max_k,
        n_kcore_shells = n_shells,
        mean_in_degree = round(ds.mean_in, digits=2),
        max_in_degree = ds.max_in,
        mean_out_degree = round(ds.mean_out, digits=2),
        max_out_degree = ds.max_out,
        mean_betweenness = round(bs.mean, digits=4),
        max_betweenness = round(bs.max, digits=4),
        mean_trophic_level = round(mean(values(tl)), digits=2),
        max_trophic_level = round(
            maximum(values(tl)), digits=2
        ),
    )
    push!(metrics_rows, row)

    println("  $(fw.site_name): S=$(nspecies(fw)), " *
            "C=$(round(c, digits=3)), k=$(max_k)")
end

metrics_df = DataFrame(metrics_rows)
CSV.write(joinpath(RES_DIR, "local_metrics.csv"), metrics_df)

# K-core details
kcore_rows = []
for fw in food_webs
    shells = kcore_decomposition(fw)
    for (k, members) in sort(collect(shells))
        push!(kcore_rows, (
            site = fw.site_name,
            shell = k,
            n_species = length(members),
            fraction = round(
                length(members) / nspecies(fw), digits=4
            )
        ))
    end
end
kcore_df = DataFrame(kcore_rows)
CSV.write(joinpath(RES_DIR, "kcore_composition.csv"), kcore_df)

println("\nMetrics saved to results/")
