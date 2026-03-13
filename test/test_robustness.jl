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
end
