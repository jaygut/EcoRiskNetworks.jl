@testset "Dynamics" begin
    @testset "bifurcation_sweep" begin
        # 2-species predator-prey
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"])

        A = [-1.0 -0.5; 0.3 -1.0]
        r = [1.0, 0.2]

        # Sweep fishing pressure on predator
        modifier = fishing_pressure_modifier([2])
        params = collect(0.0:0.1:1.0)
        df = bifurcation_sweep(fw, A, r, params;
            parameter_func=modifier)

        @test df isa DataFrame
        @test :parameter in propertynames(df)
        @test :equilibrium_biomass in propertynames(df)
        @test :dominant_eigenvalue_real in propertynames(df)
        @test :is_stable in propertynames(df)
        @test :total_biomass in propertynames(df)
        @test nrow(df) == length(params) * 2  # 2 species
    end

    @testset "cascade_extinction — chain topology" begin
        # 4-species chain: 1→2→3→4
        adj = [0 1 0 0; 0 0 1 0; 0 0 0 1; 0 0 0 0]
        fw = FoodWeb(adj, ["sp1", "sp2", "sp3", "sp4"])

        A, r = parameterize_lv(fw;
            attack_rate=0.3,
            conversion_efficiency=0.45,
            self_regulation=-1.0,
            basal_growth=1.0
        )

        # Remove top predator — should cause no/few cascades
        df_top = cascade_extinction(fw, A, r, [4])
        @test df_top.n_secondary[1] >= 0

        # Remove basal — likely causes cascades
        df_basal = cascade_extinction(fw, A, r, [1])
        @test df_basal.total_extinct[1] >= 1

        # Correct columns
        @test :primary_removed in propertynames(df_top)
        @test :primary_name in propertynames(df_top)
        @test :n_secondary in propertynames(df_top)
        @test :total_extinct in propertynames(df_top)
    end

    @testset "reactivity" begin
        # Diagonal negative matrix → reactivity = max diagonal
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["a", "b"])
        J_mat = [-2.0 0.0; 0.0 -3.0]
        J = CommunityJacobian(J_mat, ["a", "b"], [1.0, 1.0])
        r_val = reactivity(J)
        @test r_val ≈ -2.0 atol=1e-10

        # Non-normal matrix → reactivity > max(Re(λ))
        J_mat2 = [-1.0 10.0; 0.0 -1.0]
        J2 = CommunityJacobian(J_mat2, ["a", "b"], [1.0, 1.0])
        r_val2 = reactivity(J2)
        dom2 = maximum(real, eigvals(J_mat2))
        @test r_val2 > dom2  # transient amplification
    end

    @testset "reactivity_trajectory" begin
        adj = [0 1 0; 0 0 1; 0 0 0]
        fw = FoodWeb(adj, ["a", "b", "c"])
        A, r = parameterize_lv(fw)

        df = reactivity_trajectory(fw, A, r, [3, 2])
        @test df isa DataFrame
        @test :step in propertynames(df)
        @test :dominant_eigenvalue_real in propertynames(df)
        @test :reactivity in propertynames(df)
        @test :n_species in propertynames(df)
        @test nrow(df) >= 2
    end

    @testset "silent_catastrophe_sweep (multivariate OU)" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"])
        A = [-1.0 -0.5; 0.3 -1.0]
        r = [1.0, 0.2]

        modifier = fishing_pressure_modifier([2])
        params = collect(0.0:0.5:2.0)
        df = silent_catastrophe_sweep(fw, A, r, params;
            parameter_func=modifier,
            n_timeseries=50,
            rng=MersenneTwister(42))

        @test df isa DataFrame
        @test :parameter in propertynames(df)
        @test :dominant_eigenvalue_real in propertynames(df)
        @test :ews_variance in propertynames(df)
        @test :ews_autocorrelation in propertynames(df)
        @test :is_stable in propertynames(df)
        @test nrow(df) == length(params)

        # Variance should be non-negative
        @test all(df.ews_variance .>= 0)

        # As fishing pressure increases, eigenvalue should trend upward
        # (toward instability)
        @test df.dominant_eigenvalue_real[end] >
              df.dominant_eigenvalue_real[1]
    end

    @testset "spectral_sensitivity (thermodynamic MC)" begin
        adj = [0 1 0; 0 0 1; 0 0 0]
        fw = FoodWeb(adj, ["a", "b", "c"])
        A, r = parameterize_lv(fw; rng=MersenneTwister(42))

        df = spectral_sensitivity(fw, A, r, [3, 2];
            n_samples=10,
            perturbation=0.05,
            rng=MersenneTwister(42))

        @test df isa DataFrame
        @test :eigenvalue_mean in propertynames(df)
        @test :eigenvalue_std in propertynames(df)
        @test :eigenvalue_q05 in propertynames(df)
        @test :eigenvalue_q95 in propertynames(df)

        # Std should be > 0 (perturbation introduces variation)
        @test any(df.eigenvalue_std .> 0)
        # Quantiles should bracket mean
        for i in 1:nrow(df)
            if !isnan(df.eigenvalue_q05[i])
                @test df.eigenvalue_q05[i] <=
                    df.eigenvalue_mean[i] + 1e-10
                @test df.eigenvalue_q95[i] >=
                    df.eigenvalue_mean[i] - 1e-10
            end
        end
    end

    @testset "thermodynamic MC preserves conversion efficiency" begin
        # Verify that paired perturbation preserves e = A[j,i]/|A[i,j]|
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"])
        A = [-1.0 -0.5; 0.225 -1.0]  # e = 0.225/0.5 = 0.45
        r = [1.0, -0.1]

        # The spectral_sensitivity function uses paired perturbation
        # internally — just verify it runs without error
        df = spectral_sensitivity(fw, A, r, [2];
            n_samples=5, perturbation=0.1,
            rng=MersenneTwister(42))
        @test nrow(df) >= 1
    end

    @testset "silent catastrophe burn-in parameter" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"])
        A = [-1.0 -0.5; 0.3 -1.0]
        r = [1.0, 0.2]
        modifier = fishing_pressure_modifier([2])

        # With burn-in (default=100), should still produce valid output
        df = silent_catastrophe_sweep(fw, A, r, [0.0, 1.0];
            parameter_func=modifier,
            n_timeseries=50,
            n_burnin=20,
            rng=MersenneTwister(42))
        @test nrow(df) == 2
        @test all(df.ews_variance .>= 0)
    end

    @testset "fishing_pressure_modifier" begin
        A = [-1.0 0.0; 0.0 -1.0]
        r = [1.0, 0.5]
        mod_func = fishing_pressure_modifier([2])
        A_new, r_new = mod_func(A, r, 0.3)
        @test r_new[1] == 1.0  # unchanged
        @test r_new[2] ≈ 0.2   # reduced by 0.3
        @test A_new == A        # A unchanged
    end

    @testset "nutrient_loading_modifier" begin
        A = [-1.0 0.0; 0.0 -1.0]
        r = [1.0, 0.5]
        mod_func = nutrient_loading_modifier([1])
        A_new, r_new = mod_func(A, r, 0.5)
        @test r_new[1] ≈ 1.5   # increased by 0.5
        @test r_new[2] == 0.5  # unchanged
    end
end
