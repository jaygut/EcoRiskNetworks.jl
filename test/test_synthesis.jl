@testset "Synthesis" begin
    @testset "fragility_index single-site" begin
        metrics = Dict(
            "connectance" => 0.1,
            "modularity" => 0.5,
            "R50_random" => 0.3,
            "algebraic_connectivity" => 0.2
        )
        fi = fragility_index(metrics)
        @test fi isa Float64
    end

    @testset "fragility_index z-scored multi-site" begin
        # Three sites with different metrics
        m1 = Dict(
            "connectance" => 0.1,
            "modularity" => 0.8,
            "R50_random" => 0.3,
            "algebraic_connectivity" => 0.1
        )
        m2 = Dict(
            "connectance" => 0.2,
            "modularity" => 0.5,
            "R50_random" => 0.5,
            "algebraic_connectivity" => 0.3
        )
        m3 = Dict(
            "connectance" => 0.3,
            "modularity" => 0.2,
            "R50_random" => 0.7,
            "algebraic_connectivity" => 0.5
        )

        scores = fragility_index([m1, m2, m3])
        @test length(scores) == 3
        # Z-scored: mean should be approximately 0
        @test abs(mean(scores)) < 1e-10
    end

    @testset "modularity sign: higher modularity reduces fragility" begin
        # Two sites identical except modularity
        m_high_mod = Dict(
            "connectance" => 0.2,
            "modularity" => 0.9,
            "R50_random" => 0.5,
            "algebraic_connectivity" => 0.3
        )
        m_low_mod = Dict(
            "connectance" => 0.2,
            "modularity" => 0.1,
            "R50_random" => 0.5,
            "algebraic_connectivity" => 0.3
        )
        scores = fragility_index([m_high_mod, m_low_mod])
        # Higher modularity (weight=-1) should produce LOWER
        # fragility (more buffered)
        @test scores[1] < scores[2]
    end

    @testset "cross_scale_category" begin
        @test cross_scale_category(1.0, 0.8) == :fragile_central
        @test cross_scale_category(1.0, 0.2) == :fragile_peripheral
        @test cross_scale_category(-1.0, 0.8) == :robust_central
        @test cross_scale_category(-1.0, 0.2) == :robust_peripheral
    end

    @testset "category exhaustiveness" begin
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

    @testset "synthesis_table nrandom" begin
        adj = [0 1 0; 0 0 1; 0 0 0]
        fw = FoodWeb(adj, ["a", "b", "c"]; site_name="s1")

        W = [0.0 0.5; 0.3 0.0]
        cn = ConnectivityNetwork(W, ["u1", "u2"])
        mapping = Dict("s1" => 1)

        r1 = synthesis_table([fw], cn, mapping; nrandom=1)
        r10 = synthesis_table([fw], cn, mapping; nrandom=10)
        # Both should produce valid results
        @test length(r1) == 1
        @test length(r10) == 1
    end
end
