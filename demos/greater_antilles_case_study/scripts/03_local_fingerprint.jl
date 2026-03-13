# 03_local_fingerprint.jl — Scale I: Local structural profiles
#
# Experiment 1: Compute topology metrics for all 3 food webs
# Produces: results/local_metrics.csv, figures/fig1_structural_profile.png,
#           figures/fig2_kcore_architecture.png

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Statistics

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")
const FIG_DIR = joinpath(@__DIR__, "..", "figures")

mkpath(RES_DIR)
mkpath(FIG_DIR)

# --- Load data ---

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

# --- Compute structural metrics ---

println("Computing local structural profiles...")

metrics_rows = []
for fw in food_webs
    c = connectance(fw)
    mod_result = modularity_score(fw)
    ac = algebraic_connectivity(fw)
    shells = kcore_decomposition(fw)
    ds = degree_summary(fw)
    bs = betweenness_summary(fw)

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
    )
    push!(metrics_rows, row)

    println("  $(fw.site_name):")
    println("    Species: $(nspecies(fw)), Links: $(nlinks(fw))")
    println("    Connectance: $(round(c, digits=4))")
    println("    Modularity: $(round(mod_result.modularity, digits=4))")
    println("    Algebraic connectivity: $(round(ac, digits=4))")
    println("    K-core: max k=$(max_k), $(n_shells) shells")
    println("    Degree: mean_in=$(round(ds.mean_in, digits=2)), max_in=$(ds.max_in)")
    println("    Betweenness: max=$(round(bs.max, digits=4))")
end

# Save metrics table
metrics_df = DataFrame(metrics_rows)
CSV.write(joinpath(RES_DIR, "local_metrics.csv"), metrics_df)
println("\nMetrics saved to results/local_metrics.csv")

# --- K-core decomposition details ---

println("\nK-core shell composition:")
kcore_rows = []
for fw in food_webs
    shells = kcore_decomposition(fw)
    for (k, members) in sort(collect(shells))
        push!(kcore_rows, (
            site = fw.site_name,
            shell = k,
            n_species = length(members),
            fraction = round(length(members) / nspecies(fw), digits=4)
        ))
    end
end
kcore_df = DataFrame(kcore_rows)
CSV.write(joinpath(RES_DIR, "kcore_composition.csv"), kcore_df)
println("K-core composition saved to results/kcore_composition.csv")

# --- Figures placeholder ---
# Figure generation deferred to 08_make_figures.jl (requires CairoMakie)

println("\nPhase 3 complete. Run 08_make_figures.jl for visualizations.")
