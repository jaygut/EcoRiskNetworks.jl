@testset "Robustness" begin
    # 5-node star: center (1) connected to 2,3,4,5
    adj_star = zeros(Int, 5, 5)
    for i in 2:5
        adj_star[1, i] = 1
        adj_star[i, 1] = 1
    end
    fw_star = FoodWeb(adj_star, ["center", "l1", "l2", "l3", "l4"])

    @testset "sequential_removal - random" begin
        rng = MersenneTwister(42)
        result = sequential_removal(fw_star, RandomRemoval(); rng=rng)
        @test result isa DataFrame
        @test nrow(result) == 6  # step 0 + 5 removals
        @test result.fraction_removed[1] == 0.0
        @test result.fraction_removed[end] == 1.0
        @test result.metric_value[1] == 1.0  # full graph
        @test result.metric_value[end] == 0.0  # empty
    end

    @testset "sequential_removal - degree targeted" begin
        result = sequential_removal(fw_star, DegreeTargeted())
        @test nrow(result) == 6
        # Center has highest degree, removing it first should fragment
        @test result.metric_value[2] < result.metric_value[1]
    end

    @testset "collapse_threshold" begin
        rng = MersenneTwister(42)
        curve = sequential_removal(fw_star, RandomRemoval(); rng=rng)
        r50 = collapse_threshold(curve)
        @test 0.0 <= r50 <= 1.0
    end

    @testset "robustness_curve" begin
        curves = robustness_curve(
            fw_star,
            [RandomRemoval(), DegreeTargeted()];
            nrandom=10,
            rng=MersenneTwister(42)
        )
        @test haskey(curves, "random")
        @test haskey(curves, "degree")
    end

    @testset "empty food web" begin
        fw_empty = FoodWeb(zeros(Int, 0, 0), String[])
        result = sequential_removal(fw_empty, RandomRemoval())
        @test nrow(result) == 0
    end

    @testset "cascade_extinction metric" begin
        # 4-species chain: 1→2→3→4 (prey→predator)
        adj = zeros(Int, 4, 4)
        adj[1,2] = 1; adj[2,3] = 1; adj[3,4] = 1
        fw = FoodWeb(adj, ["basal", "herb", "pred1", "top"])

        # Remove basal with cascade metric — should cause cascades
        result_cascade = sequential_removal(
            fw, EcologicalRemoval([1]);
            metric=:cascade_extinction
        )
        @test result_cascade isa DataFrame
        # After removing basal, consumers lose all prey → extinct
        # metric_value at step 1 should be < 1.0 (some species extinct)
        @test result_cascade.metric_value[2] < 1.0

        # Compare: largest_component metric on same removal
        result_lc = sequential_removal(
            fw, EcologicalRemoval([1]);
            metric=:largest_component
        )
        @test result_lc isa DataFrame
    end

    @testset "robustness_curve with cascade metric" begin
        adj = zeros(Int, 5, 5)
        for i in 1:4
            adj[i, i+1] = 1
        end
        fw = FoodWeb(adj, ["s$i" for i in 1:5])

        curves = robustness_curve(
            fw,
            [RandomRemoval(), DegreeTargeted()];
            nrandom=5,
            rng=MersenneTwister(42),
            metric=:cascade_extinction
        )
        @test haskey(curves, "random")
        @test haskey(curves, "degree")
    end

    @testset "cascade: partial prey loss does not cause extinction" begin
        # Branching web: species 3 eats both 1 and 2 (two prey)
        # Removing species 1 should NOT cascade to 3, since 2 remains
        adj = zeros(Int, 3, 3)
        adj[1, 3] = 1  # 1 consumed by 3
        adj[2, 3] = 1  # 2 consumed by 3
        fw = FoodWeb(adj, ["prey1", "prey2", "consumer"])

        result = sequential_removal(
            fw, EcologicalRemoval([1]);
            metric=:cascade_extinction
        )
        # After removing prey1, consumer still has prey2
        # metric_value should reflect 2/3 surviving (not cascade)
        @test result.metric_value[2] > 0.5
    end
end
