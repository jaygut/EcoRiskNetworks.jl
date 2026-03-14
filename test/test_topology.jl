@testset "Topology" begin
    # 5-node chain: 1→2→3→4→5
    adj_chain = zeros(Int, 5, 5)
    for i in 1:4
        adj_chain[i, i+1] = 1
    end
    fw_chain = FoodWeb(adj_chain, ["s$i" for i in 1:5]; site_name="chain")

    # Complete directed graph (no self-loops)
    adj_complete = ones(Int, 4, 4) - I(4)
    fw_complete = FoodWeb(
        Int.(adj_complete),
        ["s$i" for i in 1:4]; site_name="complete"
    )

    @testset "connectance" begin
        # Chain: 4 links / 5² = 0.16
        @test connectance(fw_chain) ≈ 4 / 25
        # Complete: 12 links / 4² = 0.75
        @test connectance(fw_complete) ≈ 12 / 16
    end

    @testset "algebraic_connectivity" begin
        # Single node
        fw1 = FoodWeb(zeros(Int, 1, 1), ["s1"])
        @test algebraic_connectivity(fw1) == 0.0

        # Complete graph has high algebraic connectivity
        ac = algebraic_connectivity(fw_complete)
        @test ac > 0

        # Disconnected graph has 0 algebraic connectivity
        adj_disc = zeros(Int, 4, 4)
        adj_disc[1, 2] = 1
        adj_disc[3, 4] = 1
        fw_disc = FoodWeb(adj_disc, ["s$i" for i in 1:4])
        @test algebraic_connectivity(fw_disc) ≈ 0.0 atol=1e-10
    end

    @testset "kcore_decomposition" begin
        shells = kcore_decomposition(fw_chain)
        @test haskey(shells, 1)
        # Endpoints of chain have degree 1, so core number 1
    end

    @testset "degree_summary" begin
        ds = degree_summary(fw_chain)
        @test ds.mean_in == ds.mean_out  # Same total in/out for directed
        @test ds.max_in == 1
        @test ds.max_out == 1
    end

    @testset "betweenness_summary" begin
        bs = betweenness_summary(fw_chain)
        @test bs.max >= 0.0
    end

    @testset "modularity_score" begin
        mod = modularity_score(fw_chain)
        @test mod.modularity isa Float64
        @test length(mod.partition) == 5
    end

    @testset "trophic_level" begin
        # Chain: 1→2→3→4→5 (prey→predator)
        tl = trophic_level(fw_chain)
        @test length(tl) == 5
        # Species 1 is basal (no prey) → TL = 1
        @test tl[1] ≈ 1.0
        # Species 2 eats species 1 → TL = 2
        @test tl[2] ≈ 2.0
        # Species 5 is top predator → TL = 5
        @test tl[5] ≈ 5.0
        # Trophic levels should be monotonically increasing
        @test issorted(tl)

        # Empty food web
        fw_empty = FoodWeb(zeros(Int, 0, 0), String[])
        @test trophic_level(fw_empty) == Float64[]
    end

    @testset "trophic_pagerank" begin
        pr = trophic_pagerank(fw_chain)
        @test length(pr) == 5
        @test all(p -> p > 0, pr)
        @test sum(pr) ≈ 1.0 atol=1e-6

        # Empty food web
        fw_empty = FoodWeb(zeros(Int, 0, 0), String[])
        @test trophic_pagerank(fw_empty) == Float64[]
    end

    @testset "trophic_level with omnivory" begin
        # Omnivorous web: 1→2, 1→3, 2→3 (3 eats both 1 and 2)
        adj = zeros(Int, 3, 3)
        adj[1, 2] = 1  # 1 consumed by 2
        adj[1, 3] = 1  # 1 consumed by 3
        adj[2, 3] = 1  # 2 consumed by 3
        fw = FoodWeb(adj, ["basal", "herb", "omni"])

        tl = trophic_level(fw)
        @test tl[1] ≈ 1.0        # basal
        @test tl[2] ≈ 2.0        # eats only basal
        # Omnivore: eats basal (TL=1) and herb (TL=2) -> TL = 1 + mean(1,2) = 2.5
        @test tl[3] ≈ 2.5
    end
end
