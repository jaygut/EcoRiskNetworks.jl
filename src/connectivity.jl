"""
Regional connectivity metrics — source/sink/stepping-stone analysis.

Normalization: rank-based (quantile rank within network) to avoid
outlier squashing from heavy-tailed dispersal kernels
(Cowen et al. 2006; Treml et al. 2008).
"""

"""
    _rank_normalize(values)

Convert raw values to quantile ranks in [0, 1].
Handles ties by averaging ranks (fractional ranking).
"""
function _rank_normalize(values::AbstractVector{<:Real})
    n = length(values)
    n <= 1 && return zeros(n)

    # Assign ranks via sorting, averaging tied ranks
    order = sortperm(values)
    ranks = zeros(n)
    i = 1
    while i <= n
        j = i
        while j < n && values[order[j+1]] == values[order[i]]
            j += 1
        end
        avg_rank = (i + j) / 2.0
        for k in i:j
            ranks[order[k]] = avg_rank
        end
        i = j + 1
    end

    # Normalize to [0, 1]
    min_r, max_r = extrema(ranks)
    if min_r == max_r
        return zeros(n)  # all tied → all zero
    end
    return (ranks .- min_r) ./ (max_r - min_r)
end

"""
    source_strength(cn::ConnectivityNetwork)

Rank-normalized outgoing weight for all nodes (larval export).
Uses quantile rank across the network to avoid outlier squashing.
"""
function source_strength(cn::ConnectivityNetwork)
    n = nunits(cn)
    raw = Float64[
        sum(cn.weights[i, :]) - cn.weights[i, i] for i in 1:n
    ]
    return _rank_normalize(raw)
end

"""
    source_strength(cn::ConnectivityNetwork, node::Int)

Rank-normalized source strength for a single node.
"""
function source_strength(cn::ConnectivityNetwork, node::Int)
    return source_strength(cn)[node]
end

"""
    sink_dependence(cn::ConnectivityNetwork)

Rank-normalized incoming weight for all nodes (larval import).
Uses quantile rank across the network.
"""
function sink_dependence(cn::ConnectivityNetwork)
    n = nunits(cn)
    raw = Float64[
        sum(cn.weights[:, i]) - cn.weights[i, i] for i in 1:n
    ]
    return _rank_normalize(raw)
end

"""
    sink_dependence(cn::ConnectivityNetwork, node::Int)

Rank-normalized sink dependence for a single node.
"""
function sink_dependence(cn::ConnectivityNetwork, node::Int)
    return sink_dependence(cn)[node]
end

"""
    stepping_stone_value(cn::ConnectivityNetwork)

Rank-normalized betweenness centrality on the weighted graph
(using -log(p) distance transform). Uses quantile rank.
"""
function stepping_stone_value(cn::ConnectivityNetwork)
    bc = _weighted_betweenness_raw(cn)
    return _rank_normalize(bc)
end

"""
    stepping_stone_value(cn::ConnectivityNetwork, node::Int)

Rank-normalized stepping stone value for a single node.
"""
function stepping_stone_value(cn::ConnectivityNetwork, node::Int)
    return stepping_stone_value(cn)[node]
end

function _weighted_betweenness_raw(cn::ConnectivityNetwork)
    n = nunits(cn)
    dist_matrix = fill(Inf, n, n)
    for i in 1:n
        for j in 1:n
            if cn.weights[i, j] > 0 && i != j
                dist_matrix[i, j] = -log(cn.weights[i, j])
            end
        end
        dist_matrix[i, i] = 0.0
    end

    bc = Graphs.betweenness_centrality(
        cn.graph,
        vertices(cn.graph),
        dist_matrix
    )
    return bc
end

"""
    connectivity_role(cn::ConnectivityNetwork;
                      source_threshold=0.5,
                      sink_threshold=0.5,
                      stepping_stone_threshold=0.5)

Classify each unit's connectivity role.

Returns a vector of symbols: `:strong_source`, `:strong_sink`,
`:stepping_stone`, `:mixed`, or `:isolated`.
"""
function connectivity_role(
    cn::ConnectivityNetwork;
    source_threshold::Float64 = 0.5,
    sink_threshold::Float64 = 0.5,
    stepping_stone_threshold::Float64 = 0.5
)
    src_vals = source_strength(cn)
    snk_vals = sink_dependence(cn)
    ss_vals = stepping_stone_value(cn)

    roles = Symbol[]
    for i in 1:nunits(cn)
        is_source = src_vals[i] >= source_threshold
        is_sink = snk_vals[i] >= sink_threshold
        is_ss = ss_vals[i] >= stepping_stone_threshold

        n_roles = is_source + is_sink + is_ss
        if n_roles == 0
            push!(roles, :isolated)
        elseif n_roles > 1
            push!(roles, :mixed)
        elseif is_source
            push!(roles, :strong_source)
        elseif is_sink
            push!(roles, :strong_sink)
        else
            push!(roles, :stepping_stone)
        end
    end

    return roles
end

"""
    node_removal_impact(cn::ConnectivityNetwork, node::Int)

Measure connectivity loss when a node is removed.
Returns fraction of total network weight lost.
"""
function node_removal_impact(cn::ConnectivityNetwork, node::Int)
    total_weight = sum(cn.weights) - sum(diag(cn.weights))
    total_weight == 0 && return 0.0

    lost = sum(cn.weights[node, :]) + sum(cn.weights[:, node]) -
           2 * cn.weights[node, node]
    return lost / total_weight
end
