# 10_cascades.jl — Cascade extinction analysis
#
# Compare cascades from top-degree vs top-betweenness removals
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

println("Running cascade extinction analysis...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in food_webs
    n = nspecies(fw)
    println("\n  $(fw.site_name) ($n species):")

    A, r = parameterize_lv(fw; rng=rng)

    # Top-10 by degree
    g_undir = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g_undir, s, d)
    end
    degree_order = sortperm([degree(g_undir, v) for v in 1:n],
        rev=true)[1:min(10, n)]

    # Top-10 by betweenness
    bc = betweenness_centrality(g_undir)
    betw_order = sortperm(bc, rev=true)[1:min(10, n)]

    println("    Cascade from top-degree removals:")
    df_deg = cascade_extinction(fw, A, r, degree_order;
        enforce_feasibility=true)
    df_deg.strategy .= "degree"
    df_deg.site .= fw.site_name
    total_sec_deg = sum(df_deg.n_secondary)
    println("      Total secondary extinctions: $total_sec_deg")

    println("    Cascade from top-betweenness removals:")
    df_betw = cascade_extinction(fw, A, r, betw_order;
        enforce_feasibility=true)
    df_betw.strategy .= "betweenness"
    df_betw.site .= fw.site_name
    total_sec_betw = sum(df_betw.n_secondary)
    println("      Total secondary extinctions: $total_sec_betw")

    append!(all_results, df_deg)
    append!(all_results, df_betw)
end

CSV.write(joinpath(RES_DIR, "cascade_extinctions.csv"), all_results)
println("\nResults saved to results/cascade_extinctions.csv")
