# 10_cascades.jl -- Cascade extinction analysis
#
# Compare cascades from top-degree vs top-betweenness removals
# Runs on representative subset
# Produces: results/cascade_extinctions.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Random
using LinearAlgebra
using Statistics
using Graphs

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")
mkpath(RES_DIR)

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

# Select representative subset (same logic as script 09)
function get_river(site_name)
    parts = split(site_name, "_")
    return length(parts) >= 1 ? parts[1] : site_name
end

rivers = unique(get_river.(fw.site_name for fw in food_webs))
representative = FoodWeb[]
for river in rivers
    river_fws = filter(
        fw -> get_river(fw.site_name) == river, food_webs
    )
    isempty(river_fws) && continue
    sorted_size = sort(river_fws, by=nspecies, rev=true)
    push!(representative, sorted_size[1])
    sorted_conn = sort(
        river_fws, by=fw -> connectance(fw), rev=true
    )
    if sorted_conn[1].site_name != sorted_size[1].site_name
        push!(representative, sorted_conn[1])
    elseif length(sorted_size) > 1
        push!(representative, sorted_size[2])
    end
end

println("Running cascade extinction analysis on " *
        "$(length(representative)) webs...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in representative
    n = nspecies(fw)
    println("\n  $(fw.site_name) ($n species):")

    A, r = parameterize_lv(fw; rng=rng)

    g_undir = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g_undir, s, d)
    end
    degree_order = sortperm(
        [degree(g_undir, v) for v in 1:n], rev=true
    )[1:min(10, n)]

    bc = betweenness_centrality(g_undir)
    betw_order = sortperm(bc, rev=true)[1:min(10, n)]

    println("    Cascade from top-degree removals:")
    df_deg = cascade_extinction(fw, A, r, degree_order;
        enforce_feasibility=true)
    df_deg.strategy .= "degree"
    df_deg.site .= fw.site_name
    println("      Secondary: $(sum(df_deg.n_secondary))")

    println("    Cascade from top-betweenness removals:")
    df_betw = cascade_extinction(fw, A, r, betw_order;
        enforce_feasibility=true)
    df_betw.strategy .= "betweenness"
    df_betw.site .= fw.site_name
    println("      Secondary: $(sum(df_betw.n_secondary))")

    append!(all_results, df_deg)
    append!(all_results, df_betw)
end

CSV.write(
    joinpath(RES_DIR, "cascade_extinctions.csv"), all_results
)
println("\nResults saved to results/cascade_extinctions.csv")
