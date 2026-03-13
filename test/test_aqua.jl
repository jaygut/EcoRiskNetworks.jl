using Aqua

@testset "Aqua.jl Quality Assurance" begin
    Aqua.test_all(
        EcoRiskNetworks;
        ambiguities = false,  # Skip due to Graphs.jl method ambiguities
        stale_deps = false,   # Skip: Aqua is in extras, not deps
        deps_compat = (check_extras = false,),
    )
end
