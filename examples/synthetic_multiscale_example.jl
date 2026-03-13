# Synthetic Multi-Scale Example — EcoRiskNetworks.jl
# Full 3-scale analysis on synthetic random graphs.
# No external data required.

using EcoRiskNetworks
using Random
using DataFrames

rng = MersenneTwister(123)

println("=" ^ 60)
println("EcoRiskNetworks.jl — Synthetic Multi-Scale Demo")
println("=" ^ 60)

# === Scale I: Local Trophic Networks ===

println("\n--- Scale I: Local Trophic Networks ---\n")

sites = ["Alpha", "Beta", "Gamma"]
food_webs = FoodWeb[]

for (i, site) in enumerate(sites)
    n = 20 + 5 * i  # varying sizes
    adj = zeros(Int, n, n)
    # Cascade model: species j can eat species i if j > i
    for j in 1:n, i in 1:(j-1)
        if rand(rng) < 0.15
            adj[i, j] = 1
        end
    end
    names = ["sp_$(lpad(k, 2, '0'))" for k in 1:n]
    fw = FoodWeb(adj, names; site_name=site)
    push!(food_webs, fw)

    c = connectance(fw)
    mod_result = modularity_score(fw)
    ac = algebraic_connectivity(fw)
    shells = kcore_decomposition(fw)

    println("  $site: $(nspecies(fw)) spp, $(nlinks(fw)) links")
    println("    Connectance: $(round(c, digits=4))")
    println("    Modularity: $(round(mod_result.modularity, digits=4))")
    println("    Algebraic connectivity: $(round(ac, digits=4))")
    println("    K-core shells: $(length(shells))")

    # Robustness
    curve = sequential_removal(fw, DegreeTargeted())
    r50 = collapse_threshold(curve)
    println("    R₅₀ (degree): $(round(r50, digits=3))")
end

# === Scale II: Regional Connectivity ===

println("\n--- Scale II: Regional Connectivity ---\n")

n_units = 10
W = zeros(n_units, n_units)
for i in 1:n_units, j in 1:n_units
    i == j && continue
    W[i, j] = rand(rng) < 0.3 ? rand(rng) : 0.0
end
cn = ConnectivityNetwork(W, ["unit_$i" for i in 1:n_units])

roles = connectivity_role(cn; source_threshold=0.4,
    sink_threshold=0.4, stepping_stone_threshold=0.4)
for (id, role) in zip(cn.unit_ids, roles)
    println("  $id → $role")
end

# === Scale III: Cross-Scale Synthesis ===

println("\n--- Scale III: Cross-Scale Synthesis ---\n")

site_to_unit = Dict(
    "Alpha" => 1,
    "Beta" => 3,
    "Gamma" => 7
)

results = synthesis_table(food_webs, cn, site_to_unit)
for r in results
    println("  $(r.unit_id): fragility=$(round(r.fragility, digits=3)), " *
            "centrality=$(round(r.centrality, digits=3)) → $(r.category)")
end

println("\n" * "=" ^ 60)
println("Demo complete.")
