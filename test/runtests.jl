using Test
using EcoRiskNetworks
using Graphs
using SparseArrays
using LinearAlgebra
using DataFrames
using Random
using SHA
using TOML
using CSV
using XLSX
using DelimitedFiles
using Statistics

@testset "EcoRiskNetworks.jl" begin
    include("test_aqua.jl")
    include("test_types.jl")
    include("test_io.jl")
    include("test_topology.jl")
    include("test_robustness.jl")
    include("test_spectral.jl")
    include("test_connectivity.jl")
    include("test_synthesis.jl")
    include("test_dynamics.jl")
    include("test_edge_cases.jl")
end
