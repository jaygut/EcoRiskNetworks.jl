"""
Core types for EcoRiskNetworks.jl
"""

"""
    FoodWeb

A directed food web (trophic network) wrapping a `SimpleDiGraph`.

# Fields
- `graph::SimpleDiGraph{Int}` — directed graph (edges: prey → predator)
- `adjacency::SparseMatrixCSC{Int,Int}` — sparse adjacency matrix
- `species_names::Vector{String}` — species/guild names
- `site_name::String` — site/location identifier
- `metadata::Dict{String,Any}` — arbitrary metadata
"""
struct FoodWeb
    graph::SimpleDiGraph{Int}
    adjacency::SparseMatrixCSC{Int,Int}
    species_names::Vector{String}
    site_name::String
    metadata::Dict{String,Any}
end

"""
    FoodWeb(adjacency, species_names; site_name="", metadata=Dict())

Construct a `FoodWeb` from an adjacency matrix where `adjacency[i,j] = 1`
means species `i` is consumed by species `j` (prey → predator).
"""
function FoodWeb(
    adjacency::AbstractMatrix{<:Integer},
    species_names::Vector{String};
    site_name::String = "",
    metadata::Dict{String,Any} = Dict{String,Any}()
)
    n = size(adjacency, 1)
    @assert size(adjacency, 2) == n "Adjacency matrix must be square"
    @assert length(species_names) == n "Species names must match matrix dimensions"

    sp = sparse(adjacency)
    g = SimpleDiGraph(n)
    for j in 1:n, i in 1:n
        if sp[i, j] != 0
            add_edge!(g, i, j)
        end
    end

    return FoodWeb(g, sp, species_names, site_name, metadata)
end

"""
    nspecies(fw::FoodWeb)

Number of species in the food web.
"""
nspecies(fw::FoodWeb) = nv(fw.graph)

"""
    nlinks(fw::FoodWeb)

Number of trophic links in the food web.
"""
nlinks(fw::FoodWeb) = ne(fw.graph)

"""
    ConnectivityNetwork

A weighted directed network representing regional connectivity
(e.g., larval dispersal between reef units).

# Fields
- `graph::SimpleDiGraph{Int}` — directed graph of connections
- `weights::Matrix{Float64}` — weight matrix (e.g., dispersal probabilities)
- `unit_ids::Vector{String}` — identifiers for each unit
- `coordinates::Matrix{Float64}` — Nx2 matrix of (lon, lat) coordinates
- `metadata::Dict{String,Any}` — arbitrary metadata
"""
struct ConnectivityNetwork
    graph::SimpleDiGraph{Int}
    weights::Matrix{Float64}
    unit_ids::Vector{String}
    coordinates::Matrix{Float64}
    metadata::Dict{String,Any}
end

"""
    ConnectivityNetwork(weights, unit_ids; coordinates=zeros(0,2), metadata=Dict())

Construct a `ConnectivityNetwork` from a weight matrix.
Edges are added where `weights[i,j] > 0`.
"""
function ConnectivityNetwork(
    weights::AbstractMatrix{<:Real},
    unit_ids::Vector{String};
    coordinates::AbstractMatrix{<:Real} = zeros(length(unit_ids), 2),
    metadata::Dict{String,Any} = Dict{String,Any}()
)
    n = size(weights, 1)
    @assert size(weights, 2) == n "Weight matrix must be square"
    @assert length(unit_ids) == n "Unit IDs must match matrix dimensions"
    @assert size(coordinates, 1) == n "Coordinates must have one row per unit"

    g = SimpleDiGraph(n)
    for j in 1:n, i in 1:n
        if weights[i, j] > 0 && i != j
            add_edge!(g, i, j)
        end
    end

    return ConnectivityNetwork(
        g, Float64.(weights), unit_ids,
        Float64.(coordinates), metadata
    )
end

"""
    nunits(cn::ConnectivityNetwork)

Number of units in the connectivity network.
"""
nunits(cn::ConnectivityNetwork) = nv(cn.graph)

"""
    SynthesisResult

Cross-scale synthesis result for a single unit/site.

# Fields
- `unit_id::String` — identifier
- `fragility::Float64` — composite local fragility index
- `centrality::Float64` — composite regional centrality index
- `category::Symbol` — one of :fragile_central, :fragile_peripheral, :robust_central, :robust_peripheral
- `metrics::Dict{String,Float64}` — all component metrics
"""
struct SynthesisResult
    unit_id::String
    fragility::Float64
    centrality::Float64
    category::Symbol
    metrics::Dict{String,Float64}
end
