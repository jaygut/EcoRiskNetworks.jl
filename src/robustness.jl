"""
Sequential species removal experiments and robustness analysis.

Supports two metric modes:
- `:largest_component` — fraction of species in largest connected
  component (undirected projection, Albert et al. 2000)
- `:cascade_extinction` — fraction of species surviving after
  directed trophic cascade (Dunne et al. 2002): when a node is
  removed, consumers that lose ALL prey go secondarily extinct,
  iteratively
"""

abstract type RemovalStrategy end

"""
    RandomRemoval

Remove species in random order.
"""
struct RandomRemoval <: RemovalStrategy end

"""
    DegreeTargeted

Remove species by highest total degree first (adaptive: recalculated after each removal).
"""
struct DegreeTargeted <: RemovalStrategy end

"""
    BetweennessTargeted

Remove species by highest betweenness centrality first (adaptive).
"""
struct BetweennessTargeted <: RemovalStrategy end

"""
    KCoreTargeted

Remove species from highest k-core shell first (static ordering).
"""
struct KCoreTargeted <: RemovalStrategy end

"""
    EcologicalRemoval

Remove species in a pre-defined ecological order.
"""
struct EcologicalRemoval <: RemovalStrategy
    order::Vector{Int}
end

"""
    sequential_removal(fw, strategy; metric=:largest_component, rng=nothing)

Perform sequential species removal on a food web copy.

# Metrics
- `:largest_component` — fraction of species in largest connected component
  (undirected projection)
- `:cascade_extinction` — fraction of species surviving after directed
  trophic cascades (bottom-up: consumers lose all prey → extinct)

Returns a DataFrame with columns:
- `step` — removal step (0 = intact)
- `fraction_removed` — fraction of primary removals
- `metric_value` — value of the tracked metric
"""
function sequential_removal(
    fw::FoodWeb,
    strategy::RemovalStrategy;
    metric::Symbol = :largest_component,
    rng::Union{AbstractRNG,Nothing} = nothing
)
    n = nspecies(fw)
    n == 0 && return DataFrame(
        step = Int[], fraction_removed = Float64[],
        metric_value = Float64[]
    )

    # Build undirected graph for component tracking
    g = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g, s, d)
    end

    # Build directed graph copy for cascade metric
    dg = SimpleDiGraph(n)
    for e in edges(fw.graph)
        add_edge!(dg, src(e), dst(e))
    end

    # Identify original basal species (no prey in original graph)
    # Edges go prey → predator, so inneighbors = prey of v
    basals = Set(v for v in 1:n
                 if Graphs.indegree(fw.graph, v) == 0)

    remaining = Set(1:n)
    order = _removal_order(fw, g, strategy, remaining, rng)

    steps = Int[0]
    fracs = Float64[0.0]
    vals = Float64[_compute_metric(g, remaining, n, metric)]

    for (i, node) in enumerate(order)
        # Remove node edges from undirected graph
        for nb in collect(neighbors(g, node))
            rem_edge!(g, node, nb)
        end
        # Remove node edges from directed graph
        for nb in collect(Graphs.inneighbors(dg, node))
            rem_edge!(dg, nb, node)
        end
        for nb in collect(Graphs.outneighbors(dg, node))
            rem_edge!(dg, node, nb)
        end
        delete!(remaining, node)

        # Cascade: iteratively remove consumers with no prey
        if metric == :cascade_extinction
            changed = true
            while changed
                changed = false
                for v in collect(remaining)
                    v in basals && continue
                    # Check if v has any living prey
                    prey_alive = any(
                        u -> u in remaining,
                        Graphs.inneighbors(dg, v)
                    )
                    if !prey_alive
                        # Secondary extinction
                        for nb in collect(neighbors(g, v))
                            rem_edge!(g, v, nb)
                        end
                        for nb in collect(Graphs.inneighbors(dg, v))
                            rem_edge!(dg, nb, v)
                        end
                        for nb in collect(Graphs.outneighbors(dg, v))
                            rem_edge!(dg, v, nb)
                        end
                        delete!(remaining, v)
                        changed = true
                    end
                end
            end
        end

        push!(steps, i)
        push!(fracs, i / n)
        push!(vals, _compute_metric(g, remaining, n, metric))
    end

    return DataFrame(
        step = steps,
        fraction_removed = fracs,
        metric_value = vals
    )
end

function _removal_order(
    fw::FoodWeb, g::SimpleGraph, ::RandomRemoval,
    remaining::Set{Int}, rng
)
    r = rng === nothing ? Random.default_rng() : rng
    return shuffle(r, collect(remaining))
end

function _removal_order(
    fw::FoodWeb, g::SimpleGraph, ::DegreeTargeted,
    remaining::Set{Int}, rng
)
    order = Int[]
    rem = copy(remaining)
    g_copy = copy(g)
    while !isempty(rem)
        best = argmax(v -> degree(g_copy, v), rem)
        push!(order, best)
        for nb in collect(neighbors(g_copy, best))
            rem_edge!(g_copy, best, nb)
        end
        delete!(rem, best)
    end
    return order
end

function _removal_order(
    fw::FoodWeb, g::SimpleGraph, ::BetweennessTargeted,
    remaining::Set{Int}, rng
)
    order = Int[]
    rem = collect(remaining)
    g_copy = copy(g)
    while !isempty(rem)
        bc = Graphs.betweenness_centrality(g_copy)
        best_idx = argmax(i -> bc[rem[i]], 1:length(rem))
        best = rem[best_idx]
        push!(order, best)
        for nb in collect(neighbors(g_copy, best))
            rem_edge!(g_copy, best, nb)
        end
        deleteat!(rem, best_idx)
    end
    return order
end

function _removal_order(
    fw::FoodWeb, g::SimpleGraph, ::KCoreTargeted,
    remaining::Set{Int}, rng
)
    core_nums = Graphs.core_number(g)
    nodes = collect(remaining)
    sort!(nodes, by = v -> core_nums[v], rev = true)
    return nodes
end

function _removal_order(
    fw::FoodWeb, g::SimpleGraph, strategy::EcologicalRemoval,
    remaining::Set{Int}, rng
)
    return strategy.order
end

function _compute_metric(
    g::SimpleGraph, remaining::Set{Int}, n_total::Int,
    metric::Symbol
)
    if isempty(remaining)
        return 0.0
    end

    if metric == :largest_component
        visited = Set{Int}()
        max_size = 0
        for v in remaining
            v in visited && continue
            queue = [v]
            comp_size = 0
            while !isempty(queue)
                u = popfirst!(queue)
                u in visited && continue
                u in remaining || continue
                push!(visited, u)
                comp_size += 1
                for nb in neighbors(g, u)
                    nb in remaining && !(nb in visited) &&
                        push!(queue, nb)
                end
            end
            max_size = max(max_size, comp_size)
        end
        return max_size / n_total
    elseif metric == :cascade_extinction
        # After cascade, surviving fraction
        return length(remaining) / n_total
    else
        error("Unknown metric: $metric")
    end
end

"""
    robustness_curve(fw, strategies; nrandom=100, rng=nothing,
                     metric=:largest_component)

Run sequential removal for multiple strategies. Random removal is
averaged over `nrandom` replicates.

Returns a Dict mapping strategy name to DataFrame.
"""
function robustness_curve(
    fw::FoodWeb,
    strategies::Vector{<:RemovalStrategy};
    nrandom::Int = 100,
    rng::Union{AbstractRNG,Nothing} = nothing,
    metric::Symbol = :largest_component
)
    results = Dict{String,DataFrame}()

    for s in strategies
        name = _strategy_name(s)
        if s isa RandomRemoval
            r = rng === nothing ? Random.default_rng() : rng
            dfs = [sequential_removal(fw, s; metric=metric, rng=r)
                   for _ in 1:nrandom]
            avg = dfs[1][:, [:step, :fraction_removed]]
            avg.metric_value = mean(
                [df.metric_value for df in dfs]
            )
            results[name] = avg
        else
            results[name] = sequential_removal(
                fw, s; metric=metric)
        end
    end

    return results
end

"""
    collapse_threshold(curve; threshold=0.5)

Find the fraction of species removed at which the metric first drops
below `threshold`. Returns the R₅₀ value.
"""
function collapse_threshold(curve::DataFrame; threshold::Float64 = 0.5)
    for row in eachrow(curve)
        if row.metric_value < threshold
            return row.fraction_removed
        end
    end
    return 1.0
end

_strategy_name(::RandomRemoval) = "random"
_strategy_name(::DegreeTargeted) = "degree"
_strategy_name(::BetweennessTargeted) = "betweenness"
_strategy_name(::KCoreTargeted) = "kcore"
_strategy_name(::EcologicalRemoval) = "ecological"
