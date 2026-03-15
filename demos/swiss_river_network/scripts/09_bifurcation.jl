# 09_bifurcation.jl -- Bifurcation sweep + hysteresis (eutrophication)
#
# Sweep nutrient loading on basal species; detect fold bifurcation
# Runs on representative subset (2 per river)
# Produces: results/bifurcation_sweep.csv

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

# Select representative subset: 2 per river (largest + most connected)
# Parse river name from site_name format "River_SiteNo"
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
    # Largest by species count
    sorted_size = sort(river_fws, by=nspecies, rev=true)
    push!(representative, sorted_size[1])
    # Most connected (highest connectance) if different
    sorted_conn = sort(
        river_fws, by=fw -> connectance(fw), rev=true
    )
    if sorted_conn[1].site_name != sorted_size[1].site_name
        push!(representative, sorted_conn[1])
    elseif length(sorted_size) > 1
        push!(representative, sorted_size[2])
    end
end

println("Running bifurcation analysis on " *
        "$(length(representative)) representative webs...")

rng = MersenneTwister(42)
all_results = DataFrame()

for fw in representative
    n = nspecies(fw)
    println("\n  $(fw.site_name):")

    A, r = parameterize_lv(fw; rng=rng)
    adj = Matrix(fw.adjacency)

    # Identify basal species (have predators but no prey)
    pred_count = [sum(adj[i, :]) for i in 1:n]  # who eats i
    prey_count = [sum(adj[:, i]) for i in 1:n]  # what i eats
    basal_idx = findall(
        i -> pred_count[i] > 0 && prey_count[i] == 0, 1:n
    )
    if isempty(basal_idx)
        # Fallback: species with lowest prey-to-predator ratio
        ratios = [(prey_count[i] + 1) / (pred_count[i] + 1)
                  for i in 1:n]
        basal_idx = sortperm(ratios)[1:min(5, n)]
    end
    println("    Basal species: $(length(basal_idx))")

    modifier = nutrient_loading_modifier(basal_idx)
    forward_params = collect(0.0:0.05:2.0)

    df_fwd = bifurcation_sweep(fw, A, r, forward_params;
        parameter_func=modifier, enforce_feasibility=true)
    df_fwd.sweep .= "forward"
    df_fwd.site .= fw.site_name

    backward_params = reverse(forward_params)
    df_bwd = bifurcation_sweep(fw, A, r, backward_params;
        parameter_func=modifier, enforce_feasibility=true)
    df_bwd.sweep .= "backward"
    df_bwd.site .= fw.site_name

    append!(all_results, df_fwd)
    append!(all_results, df_bwd)

    fwd_summary = combine(
        groupby(df_fwd, :parameter),
        :total_biomass => first => :total_biomass,
        :is_stable => first => :is_stable
    )
    transition = findfirst(!identity, fwd_summary.is_stable)
    if transition !== nothing
        println("    Stability lost at nutrient loading = " *
                "$(fwd_summary.parameter[transition])")
    else
        println("    System remains stable throughout sweep")
    end
end

CSV.write(joinpath(RES_DIR, "bifurcation_sweep.csv"), all_results)
println("\nResults saved to results/bifurcation_sweep.csv")
