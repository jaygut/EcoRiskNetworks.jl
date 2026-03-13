"""
Regional connectivity metrics — source/sink/stepping-stone analysis.
"""

"""
    source_strength(cn::ConnectivityNetwork, node::Int)

Normalized outgoing weight for a node (larval export strength).
"""
function source_strength(cn::ConnectivityNetwork, node::Int)
    total_out = sum(cn.weights[node, :]) - cn.weights[node, node]
    max_out = maximum(
        sum(cn.weights[i, :]) - cn.weights[i, i]
        for i in 1:nunits(cn)
    )
    max_out == 0 && return 0.0
    return total_out / max_out
end

"""
    source_strength(cn::ConnectivityNetwork)

Source strength for all nodes.
"""
function source_strength(cn::ConnectivityNetwork)
    return [source_strength(cn, i) for i in 1:nunits(cn)]
end

"""
    sink_dependence(cn::ConnectivityNetwork, node::Int)

Normalized incoming weight for a node (larval import dependence).
"""
function sink_dependence(cn::ConnectivityNetwork, node::Int)
    total_in = sum(cn.weights[:, node]) - cn.weights[node, node]
    max_in = maximum(
        sum(cn.weights[:, i]) - cn.weights[i, i]
        for i in 1:nunits(cn)
    )
    max_in == 0 && return 0.0
    return total_in / max_in
end

"""
    sink_dependence(cn::ConnectivityNetwork)

Sink dependence for all nodes.
"""
function sink_dependence(cn::ConnectivityNetwork)
    return [sink_dependence(cn, i) for i in 1:nunits(cn)]
end

"""
    stepping_stone_value(cn::ConnectivityNetwork, node::Int)

Betweenness centrality on the weighted graph (using -log(p) distance transform).
"""
function stepping_stone_value(cn::ConnectivityNetwork, node::Int)
    bc = _weighted_betweenness(cn)
    return bc[node]
end

"""
    stepping_stone_value(cn::ConnectivityNetwork)

Stepping stone value (weighted betweenness centrality) for all nodes.
"""
function stepping_stone_value(cn::ConnectivityNetwork)
    return _weighted_betweenness(cn)
end

function _weighted_betweenness(cn::ConnectivityNetwork)
    n = nunits(cn)
    # Convert weights to distances: d = -log(p)
    # Only for edges with positive weight
    dist_matrix = fill(Inf, n, n)
    for i in 1:n
        for j in 1:n
            if cn.weights[i, j] > 0 && i != j
                dist_matrix[i, j] = -log(cn.weights[i, j])
            end
        end
        dist_matrix[i, i] = 0.0
    end

    # Use Graphs.jl betweenness on the directed graph with distance weights
    bc = Graphs.betweenness_centrality(
        cn.graph,
        vertices(cn.graph),
        dist_matrix
    )
    # Normalize
    max_bc = maximum(bc)
    max_bc == 0 && return bc
    return bc ./ max_bc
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
