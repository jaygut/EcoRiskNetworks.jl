@testset "Spectral" begin
    @testset "solve_equilibrium_lv" begin
        # 2-species: competitive LV with known equilibrium
        A = [-1.0 -0.5; -0.5 -1.0]
        r = [1.0, 1.0]
        xstar = solve_equilibrium_lv(A, r)
        # x* = -A⁻¹r = [2/3, 2/3]
        @test xstar ≈ [2/3, 2/3] atol=1e-10
    end

    @testset "build_jacobian" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"]; site_name="test")

        A = [-1.0 -0.5; 0.3 -1.0]
        r = [1.0, 0.5]
        xstar = solve_equilibrium_lv(A, r)
        J = build_jacobian(fw, A, r; equilibrium=xstar)

        @test J isa CommunityJacobian
        @test size(J.matrix) == (2, 2)
        # J[i,j] = x*[i] * A[i,j]
        @test J.matrix[1, 1] ≈ xstar[1] * A[1, 1]
        @test J.matrix[1, 2] ≈ xstar[1] * A[1, 2]
    end

    @testset "jacobian_eigenvalues and stability" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"])

        # Stable system: diagonal dominance
        A = [-2.0 -0.1; 0.1 -2.0]
        r = [1.0, 1.0]
        J = build_jacobian(fw, A, r)
        @test is_stable(J)

        evals = jacobian_eigenvalues(J)
        @test all(e -> real(e) < 0, evals)
        @test real(evals[1]) >= real(evals[2])  # sorted descending
    end

    @testset "dominant_eigenvalue" begin
        adj = [0 1; 0 0]
        fw = FoodWeb(adj, ["prey", "pred"])
        A = [-2.0 -0.1; 0.1 -2.0]
        r = [1.0, 1.0]
        J = build_jacobian(fw, A, r)
        dom = dominant_eigenvalue(J)
        @test real(dom) < 0  # stable
    end

    @testset "early_warning_signals" begin
        # Simple increasing variance signal
        ts = Float64[randn(MersenneTwister(42)) * (1 + 0.1*i) for i in 1:50]
        ews = early_warning_signals(ts)
        @test ews isa DataFrame
        @test :variance in propertynames(ews)
        @test :autocorrelation in propertynames(ews)
        @test :skewness in propertynames(ews)
    end
end
