@testset "Edge Cases" begin
    @testset "Empty food web" begin
        fw = FoodWeb(zeros(Int, 0, 0), String[])
        @test nspecies(fw) == 0
        @test nlinks(fw) == 0
        @test connectance(fw) == 0.0
    end

    @testset "Single node food web" begin
        fw = FoodWeb(zeros(Int, 1, 1), ["solo"])
        @test nspecies(fw) == 1
        @test nlinks(fw) == 0
        @test connectance(fw) == 0.0
        @test algebraic_connectivity(fw) == 0.0

        ds = degree_summary(fw)
        @test ds.mean_in == 0.0
    end

    @testset "Self-loop food web" begin
        adj = [1 1; 0 1]  # self-loops on species 1 and 2
        fw = FoodWeb(adj, ["a", "b"])
        @test nspecies(fw) == 2

        # K-core should work despite self-loops
        shells = kcore_decomposition(fw)
        @test length(shells) > 0

        # Modularity should work
        mod = modularity_score(fw)
        @test mod.modularity isa Float64
    end

    @testset "Fully connected food web" begin
        n = 5
        adj = ones(Int, n, n) - I(n)
        fw = FoodWeb(Int.(adj), ["s$i" for i in 1:n])
        @test connectance(fw) == (n * (n - 1)) / n^2
        @test algebraic_connectivity(fw) > 0

        # Robustness: complete graph degrades gracefully
        curve = sequential_removal(fw, RandomRemoval();
            rng=MersenneTwister(42))
        @test curve.metric_value[1] == 1.0
    end

    @testset "Disconnected food web" begin
        # Two disconnected components
        adj = zeros(Int, 6, 6)
        adj[1, 2] = 1; adj[2, 3] = 1  # component 1
        adj[4, 5] = 1; adj[5, 6] = 1  # component 2
        fw = FoodWeb(adj, ["s$i" for i in 1:6])

        @test algebraic_connectivity(fw) ≈ 0.0 atol=1e-10

        curve = sequential_removal(fw, DegreeTargeted())
        # Largest component starts at 3/6 = 0.5
        @test curve.metric_value[1] == 0.5
    end

    @testset "Empty connectivity network" begin
        W = zeros(3, 3)
        cn = ConnectivityNetwork(W, ["a", "b", "c"])
        @test all(source_strength(cn) .== 0.0)
        @test all(sink_dependence(cn) .== 0.0)
        @test all(connectivity_role(cn) .== :isolated)
    end

    @testset "Single node connectivity" begin
        W = zeros(1, 1)
        cn = ConnectivityNetwork(W, ["solo"])
        @test nunits(cn) == 1
        @test source_strength(cn, 1) == 0.0
        @test node_removal_impact(cn, 1) == 0.0
    end

    @testset "Spectral: unstable system" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["a", "b"])
        # Positive diagonal = unstable
        A = [1.0 0.0; 0.0 1.0]
        r = [1.0, 1.0]
        xstar = [1.0, 1.0]  # provide directly
        J = build_jacobian(fw, A, r; equilibrium=xstar)
        @test !is_stable(J)
        @test real(dominant_eigenvalue(J)) > 0
    end

    @testset "Synthesis: missing site mapping" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["a", "b"]; site_name="missing")
        W = [0.0 0.5; 0.3 0.0]
        cn = ConnectivityNetwork(W, ["u1", "u2"])
        # No mapping for "missing" site
        results = synthesis_table([fw], cn, Dict("other" => 1))
        @test isempty(results)
    end

    @testset "EWS on constant timeseries" begin
        ts = ones(50)
        ews = early_warning_signals(ts)
        @test all(ews.variance .== 0.0)
    end
end
