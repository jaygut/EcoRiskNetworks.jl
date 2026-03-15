# 11_silent_catastrophe_enhanced.jl -- Silent catastrophe sweep
#
# Eigenvalue crosses zero while EWS remain flat (eutrophication)
# Produces: results/silent_catastrophe_sweep.csv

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

println("Running silent catastrophe analysis on " *
        "$(length(representative)) webs...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in representative
    n = nspecies(fw)
    println("\n  $(fw.site_name):")

    A, r = parameterize_lv(fw; rng=rng)
    adj = Matrix(fw.adjacency)

    # Identify basal species for nutrient loading
    pred_count = [sum(adj[i, :]) for i in 1:n]
    prey_count = [sum(adj[:, i]) for i in 1:n]
    basal_idx = findall(
        i -> pred_count[i] > 0 && prey_count[i] == 0, 1:n
    )
    if isempty(basal_idx)
        ratios = [(prey_count[i] + 1) / (pred_count[i] + 1)
                  for i in 1:n]
        basal_idx = sortperm(ratios)[1:min(5, n)]
    end

    modifier = nutrient_loading_modifier(basal_idx)
    params = collect(0.0:0.02:2.0)

    println("    Sweeping nutrient loading " *
            "($(length(params)) steps)...")
    df = silent_catastrophe_sweep(fw, A, r, params;
        parameter_func=modifier,
        noise_amplitude=0.01,
        n_timeseries=200,
        n_burnin=100,
        rng=MersenneTwister(42 + hash(fw.site_name))
    )
    df.site .= fw.site_name

    cross_idx = findfirst(df.dominant_eigenvalue_real .> 0)
    if cross_idx !== nothing
        println("    Eigenvalue crosses zero at p = " *
                "$(df.parameter[cross_idx])")
        ews_ratio = df.ews_variance[cross_idx] /
            max(df.ews_variance[1], 1e-10)
        println("    EWS variance ratio: " *
                "$(round(ews_ratio, digits=2))x")
        if ews_ratio < 5.0
            println("    -> SILENT CATASTROPHE detected")
        end
    else
        println("    No zero-crossing in sweep range")
    end

    append!(all_results, df)
end

CSV.write(joinpath(RES_DIR, "silent_catastrophe_sweep.csv"),
    all_results)
println("\nResults saved")
