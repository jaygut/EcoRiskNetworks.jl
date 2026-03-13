"""
Structural topology metrics for food webs.
"""

"""
Build undirected projection of a food web, skipping self-loops.
"""
function _undirected_projection(fw::FoodWeb)
    g = SimpleGraph(nspecies(fw))
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g, s, d)
    end
    return g
end

"""
    connectance(fw::FoodWeb)

Directed connectance: L / S² where L = number of links, S = number of species.
"""
function connectance(fw::FoodWeb)
    s = nspecies(fw)
    s == 0 && return 0.0
    return nlinks(fw) / s^2
end

"""
    modularity_score(fw::FoodWeb)

Compute modularity using label propagation on the undirected projection.
Returns `(modularity_value, partition)`.
"""
function modularity_score(fw::FoodWeb)
    g_undir = _undirected_projection(fw)
    partition = Graphs.label_propagation(g_undir)[1]
    mod_val = Graphs.modularity(g_undir, partition)
    return (modularity = mod_val, partition = partition)
end

"""
    algebraic_connectivity(fw::FoodWeb)

Second smallest eigenvalue (λ₂) of the Laplacian of the undirected projection.
Returns 0.0 for disconnected or trivial graphs.
"""
function algebraic_connectivity(fw::FoodWeb)
    n = nspecies(fw)
    n <= 1 && return 0.0

    g_undir = _undirected_projection(fw)

    L = Matrix(Float64.(laplacian_matrix(g_undir)))
    evals = eigvals(Symmetric(L))
    return evals[2]
end

"""
    kcore_decomposition(fw::FoodWeb)

K-core decomposition of the undirected projection.
Returns a Dict mapping core number to vector of species indices.
"""
function kcore_decomposition(fw::FoodWeb)
    g_undir = _undirected_projection(fw)

    core_nums = Graphs.core_number(g_undir)
    shells = Dict{Int,Vector{Int}}()
    for (i, k) in enumerate(core_nums)
        push!(get!(shells, k, Int[]), i)
    end
    return shells
end

"""
    degree_summary(fw::FoodWeb)

Summary statistics for in-degree and out-degree distributions.
"""
function degree_summary(fw::FoodWeb)
    g = fw.graph
    n = nspecies(fw)
    n == 0 && return (
        mean_in = 0.0, max_in = 0, std_in = 0.0,
        mean_out = 0.0, max_out = 0, std_out = 0.0
    )

    ind = Float64.(Graphs.indegree(g))
    outd = Float64.(Graphs.outdegree(g))

    return (
        mean_in = mean(ind), max_in = Int(maximum(ind)),
        std_in = std(ind; corrected=false),
        mean_out = mean(outd), max_out = Int(maximum(outd)),
        std_out = std(outd; corrected=false)
    )
end

"""
    betweenness_summary(fw::FoodWeb)

Summary statistics for betweenness centrality on the directed graph.
"""
function betweenness_summary(fw::FoodWeb)
    n = nspecies(fw)
    n == 0 && return (mean = 0.0, max = 0.0, std = 0.0)

    bc = Graphs.betweenness_centrality(fw.graph)
    return (
        mean = mean(bc),
        max = maximum(bc),
        std = std(bc; corrected=false)
    )
end
