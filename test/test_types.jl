@testset "Types" begin
    @testset "FoodWeb construction" begin
        # 3-species chain: 1→2→3
        adj = [0 1 0; 0 0 1; 0 0 0]
        names = ["prey", "mid", "top"]
        fw = FoodWeb(adj, names; site_name="test")

        @test nspecies(fw) == 3
        @test nlinks(fw) == 2
        @test fw.site_name == "test"
        @test fw.species_names == names
    end

    @testset "FoodWeb validation" begin
        # Non-square matrix
        @test_throws AssertionError FoodWeb(
            [0 1; 0 0; 0 0], ["a", "b", "c"]
        )
        # Wrong number of names
        @test_throws AssertionError FoodWeb(
            [0 1; 0 0], ["a"]
        )
    end

    @testset "ConnectivityNetwork construction" begin
        W = [0.0 0.5 0.0; 0.3 0.0 0.2; 0.0 0.1 0.0]
        ids = ["u1", "u2", "u3"]
        coords = [1.0 2.0; 3.0 4.0; 5.0 6.0]
        cn = ConnectivityNetwork(W, ids; coordinates=coords)

        @test nunits(cn) == 3
        @test cn.unit_ids == ids
        @test cn.weights == W
    end

    @testset "SynthesisResult" begin
        sr = SynthesisResult(
            "unit1", 0.7, 0.8, :fragile_central,
            Dict("connectance" => 0.1)
        )
        @test sr.unit_id == "unit1"
        @test sr.category == :fragile_central
    end
end
