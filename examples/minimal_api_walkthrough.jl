# Minimal API Walkthrough — EcoRiskNetworks.jl
# Works with synthetic data, no external datasets required.

using EcoRiskNetworks
using Random

# --- Scale I: Local trophic network ---

# Create a synthetic 10-species food web
rng = MersenneTwister(42)
n = 10
adj = zeros(Int, n, n)
for i in 1:n, j in 1:n
    if i != j && rand(rng) < 0.2
        adj[i, j] = 1
    end
end
names = ["sp_$i" for i in 1:n]
fw = FoodWeb(adj, names; site_name="synthetic")

println("Species: $(nspecies(fw)), Links: $(nlinks(fw))")
println("Connectance: $(connectance(fw))")
println("Algebraic connectivity: $(algebraic_connectivity(fw))")

# K-core decomposition
shells = kcore_decomposition(fw)
println("K-core shells: $shells")

# Robustness analysis
curve = sequential_removal(fw, DegreeTargeted())
r50 = collapse_threshold(curve)
println("R₅₀ (degree-targeted): $r50")

# --- Scale II: Regional connectivity ---

# Synthetic 5-unit connectivity network
W = zeros(5, 5)
W[1,2] = 0.8; W[1,3] = 0.3
W[2,3] = 0.5; W[2,4] = 0.2
W[3,5] = 0.6; W[4,5] = 0.4
cn = ConnectivityNetwork(W, ["reef_$i" for i in 1:5])

roles = connectivity_role(cn)
println("Connectivity roles: $roles")

# --- Scale III: Cross-scale synthesis ---

cat = cross_scale_category(0.7, 0.8)
println("Category (high fragility, high centrality): $cat")

println("\nDone! All three scales demonstrated.")
