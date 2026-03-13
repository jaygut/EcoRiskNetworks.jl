@testset "Synthesis" begin
    @testset "fragility_index" begin
        metrics = Dict(
            "connectance" => 0.1,
            "modularity" => 0.5,
            "R50_random" => 0.3,
            "algebraic_connectivity" => 0.2
        )
        fi = fragility_index(metrics)
        @test fi isa Float64
    end

    @testset "cross_scale_category" begin
        @test cross_scale_category(1.0, 0.8) == :fragile_central
        @test cross_scale_category(1.0, 0.2) == :fragile_peripheral
        @test cross_scale_category(-1.0, 0.8) == :robust_central
        @test cross_scale_category(-1.0, 0.2) == :robust_peripheral
    end

    @testset "category exhaustiveness" begin
        # All combinations must produce a valid category
        valid = Set([:fragile_central, :fragile_peripheral,
                     :robust_central, :robust_peripheral])
        for frag in [-1.0, 0.0, 1.0], cent in [0.0, 0.5, 1.0]
            cat = cross_scale_category(frag, cent;
                fragility_threshold=0.0,
                centrality_threshold=0.5
            )
            @test cat in valid
        end
    end

    @testset "centrality_index" begin
        W = [0.0 0.8 0.2; 0.0 0.0 0.5; 0.0 0.0 0.0]
        cn = ConnectivityNetwork(W, ["u1", "u2", "u3"])
        ci = centrality_index(cn, 1)
        @test ci isa Float64
        @test ci >= 0.0
    end

    @testset "synthesis_table" begin
        # Small example
        adj = [0 1 0; 0 0 1; 0 0 0]
        fw = FoodWeb(adj, ["a", "b", "c"]; site_name="site1")

        W = [0.0 0.5; 0.3 0.0]
        cn = ConnectivityNetwork(W, ["u1", "u2"])

        mapping = Dict("site1" => 1)
        results = synthesis_table([fw], cn, mapping)

        @test length(results) == 1
        @test results[1] isa SynthesisResult
        @test results[1].unit_id == "u1"
        valid = Set([:fragile_central, :fragile_peripheral,
                     :robust_central, :robust_peripheral])
        @test results[1].category in valid
    end
end
