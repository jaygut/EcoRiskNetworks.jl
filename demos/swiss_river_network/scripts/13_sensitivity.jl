# 13_sensitivity.jl -- Monte Carlo sensitivity envelopes
#
# Thermodynamic MC with conversion efficiency constraints
# Runs on representative subset
# Produces: results/spectral_sensitivity.csv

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

# Representative subset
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

println("Running Monte Carlo sensitivity on " *
        "$(length(representative)) webs...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in representative
    n = nspecies(fw)
    println("\n  $(fw.site_name):")

    A, r = parameterize_lv(fw; rng=rng)
    adj = Matrix(fw.adjacency)

    total_degree = [sum(adj[i, :]) + sum(adj[:, i])
                    for i in 1:n]
    top_idx = sortperm(total_degree, rev=true)[1:min(30, n)]
    sort!(top_idx)

    A_sub = A[top_idx, top_idx]
    r_sub = r[top_idx]
    adj_sub = adj[top_idx, top_idx]
    names_sub = fw.species_names[top_idx]
    fw_sub = FoodWeb(adj_sub, names_sub;
        site_name=fw.site_name)

    result = solve_equilibrium_lv(
        A_sub, r_sub; enforce_feasibility=true
    )
    removal_order = sortperm(abs.(result.equilibrium))

    println("    Running 100 Monte Carlo samples...")
    df = spectral_sensitivity(
        fw_sub, A_sub, r_sub, removal_order;
        n_samples=100,
        perturbation=0.1,
        rng=MersenneTwister(42 + hash(fw.site_name))
    )
    df.site .= fw.site_name

    mean_width = mean(df.eigenvalue_q95 .- df.eigenvalue_q05)
    println("    Mean 90%% CI width: " *
            "$(round(mean_width, digits=4))")

    append!(all_results, df)
end

CSV.write(joinpath(RES_DIR, "spectral_sensitivity.csv"),
    all_results)
println("\nResults saved")
