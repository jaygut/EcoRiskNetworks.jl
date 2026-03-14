@testset "Connectivity" begin
    # 3-node directed weighted graph
    # 1 → 2 (0.8), 1 → 3 (0.2), 2 → 3 (0.5)
    W = [0.0 0.8 0.2; 0.0 0.0 0.5; 0.0 0.0 0.0]
    cn = ConnectivityNetwork(W, ["u1", "u2", "u3"])

    @testset "source_strength (rank-normalized)" begin
        ss = source_strength(cn)
        @test length(ss) == 3
        # Rank-normalized: values in [0,1]
        @test all(0.0 .<= ss .<= 1.0)
        # Node 1 has highest outgoing (1.0) → rank 1.0
        @test ss[1] == 1.0
        # Node 3 has no outgoing → rank 0.0
        @test ss[3] == 0.0
    end

    @testset "sink_dependence (rank-normalized)" begin
        sd = sink_dependence(cn)
        @test length(sd) == 3
        @test all(0.0 .<= sd .<= 1.0)
        # Node 1 has no incoming → rank 0.0
        @test sd[1] == 0.0
        # Node 2 gets 0.8, Node 3 gets 0.7 → Node 2 rank higher
        @test sd[2] > sd[3]
    end

    @testset "stepping_stone_value" begin
        ssv = stepping_stone_value(cn)
        @test length(ssv) == 3
        # Node 2 is a stepping stone between 1 and 3
        @test ssv[2] >= ssv[1]
        @test ssv[2] >= ssv[3]
    end

    @testset "connectivity_role" begin
        roles = connectivity_role(cn;
            source_threshold=0.5,
            sink_threshold=0.5,
            stepping_stone_threshold=0.5
        )
        @test length(roles) == 3
        @test roles[1] == :strong_source
        # All roles are valid symbols
        valid = Set([:strong_source, :strong_sink, :stepping_stone,
                     :mixed, :isolated])
        for r in roles
            @test r in valid
        end
    end

    @testset "node_removal_impact" begin
        impact = node_removal_impact(cn, 2)
        @test 0.0 <= impact <= 1.0
        # Removing node 2 loses edges 1→2, 2→3
    end

    @testset "isolated nodes" begin
        W_iso = zeros(3, 3)
        cn_iso = ConnectivityNetwork(W_iso, ["a", "b", "c"])
        roles = connectivity_role(cn_iso)
        @test all(r -> r == :isolated, roles)
    end
end
