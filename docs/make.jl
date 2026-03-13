using Documenter
using EcoRiskNetworks

makedocs(
    sitename = "EcoRiskNetworks.jl",
    modules = [EcoRiskNetworks],
    pages = [
        "Home" => "index.md",
        "API Reference" => "api.md"
    ]
)
