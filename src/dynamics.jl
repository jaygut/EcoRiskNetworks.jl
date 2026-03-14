"""
Dynamic simulations — bifurcation, cascade, reactivity, silent catastrophe,
and Monte Carlo sensitivity analysis.
"""

"""
    fishing_pressure_modifier(targets::Vector{Int})

Return a parameter modifier function that increases mortality on
target species (e.g., top predators) by subtracting `p` from their
growth rates.
"""
function fishing_pressure_modifier(targets::Vector{Int})
    return (A, r, p) -> begin
        r_new = copy(r)
        for t in targets
            r_new[t] -= p
        end
        return (copy(A), r_new)
    end
end

"""
    nutrient_loading_modifier(basals::Vector{Int})

Return a parameter modifier that increases basal species growth
rates by adding `p` (nutrient enrichment / eutrophication).
"""
function nutrient_loading_modifier(basals::Vector{Int})
    return (A, r, p) -> begin
        r_new = copy(r)
        for b in basals
            r_new[b] += p
        end
        return (copy(A), r_new)
    end
end

"""
    bifurcation_sweep(fw, A, r, param_values;
        parameter_func, enforce_feasibility=true)

Sweep a parameter and track equilibria and stability.

# Arguments
- `parameter_func(A, r, p) -> (A', r')`: modifies parameters
- `param_values`: vector of parameter values to sweep

Returns a DataFrame with columns: `parameter`, `species_index`,
`equilibrium_biomass`, `dominant_eigenvalue_real`, `is_stable`,
`total_biomass`.
"""
function bifurcation_sweep(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real},
    param_values::AbstractVector{<:Real};
    parameter_func::Function,
    enforce_feasibility::Bool = true
)
    n = nspecies(fw)
    rows_param = Float64[]
    rows_sp = Int[]
    rows_biomass = Float64[]
    rows_dom = Float64[]
    rows_stable = Bool[]
    rows_total = Float64[]

    for p in param_values
        A_mod, r_mod = parameter_func(A, r, p)

        if enforce_feasibility
            result = solve_equilibrium_lv(
                A_mod, r_mod; enforce_feasibility=true
            )
            xstar = result.equilibrium
        else
            xstar = solve_equilibrium_lv(A_mod, r_mod)
        end

        # Compute Jacobian and dominant eigenvalue
        J_mat = diagm(xstar) * Matrix(A_mod)
        evals = eigvals(J_mat)
        dom = maximum(real, evals)
        stable = dom < 0

        total = sum(max.(xstar, 0.0))

        for i in 1:n
            push!(rows_param, Float64(p))
            push!(rows_sp, i)
            push!(rows_biomass, xstar[i])
            push!(rows_dom, dom)
            push!(rows_stable, stable)
            push!(rows_total, total)
        end
    end

    return DataFrame(
        parameter = rows_param,
        species_index = rows_sp,
        equilibrium_biomass = rows_biomass,
        dominant_eigenvalue_real = rows_dom,
        is_stable = rows_stable,
        total_biomass = rows_total
    )
end

"""
    cascade_extinction(fw, A, r, primary_removals;
        extinction_threshold=1e-6, enforce_feasibility=true)

Simulate cascade extinctions by removing species one at a time
and counting secondary extinctions from re-equilibration.

Returns a DataFrame with: `primary_removed`, `primary_name`,
`n_secondary`, `secondary_names`, `total_extinct`.
"""
function cascade_extinction(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real},
    primary_removals::Vector{Int};
    extinction_threshold::Float64 = 1e-6,
    enforce_feasibility::Bool = true
)
    n = nspecies(fw)
    rows_removed = Int[]
    rows_name = String[]
    rows_nsec = Int[]
    rows_secnames = Vector{String}[]
    rows_total = Int[]

    for sp in primary_removals
        # Remove primary species
        remaining = setdiff(1:n, [sp])
        A_sub = Float64.(A[remaining, remaining])
        r_sub = Float64.(r[remaining])

        if enforce_feasibility
            result = solve_equilibrium_lv(
                A_sub, r_sub; enforce_feasibility=true
            )
            xstar = result.equilibrium
            # Count secondary extinctions
            n_secondary = count(
                i -> !(i in result.surviving), 1:length(remaining)
            )
            sec_indices = [
                remaining[i] for i in 1:length(remaining)
                if !(i in result.surviving)
            ]
        else
            xstar = solve_equilibrium_lv(A_sub, r_sub)
            sec_indices = [
                remaining[i] for i in 1:length(remaining)
                if xstar[i] < extinction_threshold
            ]
            n_secondary = length(sec_indices)
        end

        sec_names = [fw.species_names[i] for i in sec_indices]

        push!(rows_removed, sp)
        push!(rows_name, fw.species_names[sp])
        push!(rows_nsec, n_secondary)
        push!(rows_secnames, sec_names)
        push!(rows_total, 1 + n_secondary)
    end

    return DataFrame(
        primary_removed = rows_removed,
        primary_name = rows_name,
        n_secondary = rows_nsec,
        secondary_names = [join(sn, "; ") for sn in rows_secnames],
        total_extinct = rows_total
    )
end

"""
    reactivity(J::CommunityJacobian)

Reactivity: maximum eigenvalue of the Hermitian part (J + J')/2.
Positive reactivity means perturbations are transiently amplified
even when the system is asymptotically stable.
"""
function reactivity(J::CommunityJacobian)
    H = (J.matrix + J.matrix') / 2
    return maximum(real, eigvals(H))
end

"""
    reactivity_trajectory(fw, A, r, removal_sequence;
        enforce_feasibility=true)

Track reactivity alongside dominant eigenvalue through species removal.

Returns a DataFrame with: `step`, `dominant_eigenvalue_real`,
`reactivity`, `n_species`.
"""
function reactivity_trajectory(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real},
    removal_sequence::Vector{Int};
    enforce_feasibility::Bool = true
)
    n = nspecies(fw)
    remaining = collect(1:n)
    A_work = Float64.(Matrix(A))
    r_work = Float64.(Vector(r))

    steps = Int[]
    dom_eig = Float64[]
    react = Float64[]
    n_sp = Int[]

    function compute_step!(step_num)
        nr = length(remaining)
        A_sub = A_work[remaining, remaining]
        r_sub = r_work[remaining]

        if enforce_feasibility
            result = solve_equilibrium_lv(
                A_sub, r_sub; enforce_feasibility=true
            )
            xstar = zeros(nr)
            for (i, si) in enumerate(result.surviving)
                xstar[si] = result.equilibrium[si]
            end
        else
            xstar = solve_equilibrium_lv(A_sub, r_sub)
        end

        J_mat = diagm(xstar) * A_sub
        evals = eigvals(J_mat)
        dom = maximum(real, evals)

        H = (J_mat + J_mat') / 2
        r_val = maximum(real, eigvals(H))

        push!(steps, step_num)
        push!(dom_eig, dom)
        push!(react, r_val)
        push!(n_sp, nr)
    end

    # Initial state
    compute_step!(0)

    for (step, sp_idx) in enumerate(removal_sequence)
        pos = findfirst(==(sp_idx), remaining)
        pos === nothing && continue
        deleteat!(remaining, pos)
        isempty(remaining) && break
        compute_step!(step)
    end

    return DataFrame(
        step = steps,
        dominant_eigenvalue_real = dom_eig,
        reactivity = react,
        n_species = n_sp
    )
end

"""
    silent_catastrophe_sweep(fw, A, r, param_values;
        parameter_func, noise_amplitude=0.01,
        n_timeseries=200, n_burnin=100, rng=nothing)

Sweep a parameter and compute both spectral stability and early
warning signals (EWS) at each value. Uses Euler-Maruyama on the
full N-dimensional multivariate Ornstein-Uhlenbeck process:

    dX = J · X dt + σ · dW

where J is the community Jacobian at equilibrium, X is the
deviation from equilibrium, and W is N-dimensional Brownian
motion. EWS (variance, lag-1 autocorrelation) are computed on
the total community biomass signal X_total(t) = Σᵢ xᵢ(t).

A burn-in period (`n_burnin` steps, default 100) is discarded
before recording the time series, allowing the OU process to
reach its stationary distribution. This prevents transient
dynamics from biasing EWS estimates, which is especially
important near bifurcation where mixing times are long.

This captures the multivariate structure of the community
response: compensatory dynamics between species can mask
instability from scalar EWS, which is the mechanism behind
the "silent catastrophe" — eigenvalue crossing zero while
aggregate EWS remain flat.

Returns a DataFrame with: `parameter`, `dominant_eigenvalue_real`,
`ews_variance`, `ews_autocorrelation`, `is_stable`.
"""
function silent_catastrophe_sweep(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real},
    param_values::AbstractVector{<:Real};
    parameter_func::Function,
    noise_amplitude::Float64 = 0.01,
    n_timeseries::Int = 200,
    n_burnin::Int = 100,
    rng::Union{AbstractRNG,Nothing} = nothing
)
    _rng = rng === nothing ? MersenneTwister(42) : rng

    rows_param = Float64[]
    rows_dom = Float64[]
    rows_var = Float64[]
    rows_ac = Float64[]
    rows_stable = Bool[]

    for p in param_values
        A_mod, r_mod = parameter_func(A, r, p)

        result = solve_equilibrium_lv(
            A_mod, r_mod; enforce_feasibility=true
        )
        xstar = result.equilibrium

        # Full Jacobian at equilibrium
        J_mat = diagm(xstar) * Matrix(A_mod)
        evals = eigvals(J_mat)
        dom = maximum(real, evals)
        stable = dom < 0

        # Identify surviving species for simulation
        surviving = result.surviving
        n_surv = length(surviving)

        if n_surv == 0
            push!(rows_param, Float64(p))
            push!(rows_dom, dom)
            push!(rows_var, 0.0)
            push!(rows_ac, 0.0)
            push!(rows_stable, stable)
            continue
        end

        # Subsetted Jacobian for surviving species
        J_sub = J_mat[surviving, surviving]

        # N-dimensional multivariate OU: dX = J·X dt + σ·dW
        dt = 0.1
        X = zeros(n_surv)

        # Burn-in: run simulation to reach stationary distribution
        # before recording EWS time series
        for _ in 1:n_burnin
            dW = sqrt(dt) .* randn(_rng, n_surv)
            X .+= J_sub * X .* dt .+
                noise_amplitude .* dW
        end

        # Record time series after burn-in
        ts_total = zeros(n_timeseries)
        for t in 1:n_timeseries
            dW = sqrt(dt) .* randn(_rng, n_surv)
            X .+= J_sub * X .* dt .+
                noise_amplitude .* dW
            ts_total[t] = sum(X)
        end

        # Compute EWS on total community biomass signal
        ts_var = var(ts_total)
        # Lag-1 autocorrelation
        if n_timeseries > 1
            x1 = ts_total[1:end-1]
            x2 = ts_total[2:end]
            μ = mean(ts_total)
            v = var(ts_total)
            ac = v > 0 ?
                mean((x1 .- μ) .* (x2 .- μ)) / v : 0.0
        else
            ac = 0.0
        end

        push!(rows_param, Float64(p))
        push!(rows_dom, dom)
        push!(rows_var, ts_var)
        push!(rows_ac, ac)
        push!(rows_stable, stable)
    end

    return DataFrame(
        parameter = rows_param,
        dominant_eigenvalue_real = rows_dom,
        ews_variance = rows_var,
        ews_autocorrelation = rows_ac,
        is_stable = rows_stable
    )
end

"""
    spectral_sensitivity(fw, A, r, removal_sequence;
        n_samples=100, perturbation=0.1, rng=nothing)

Thermodynamic Monte Carlo sensitivity: perturb attack rates while
preserving conversion efficiency ratios (A[j,i]/|A[i,j]| = e).

For each predation pair (i,j) where A[i,j] < 0 (prey loss) and
A[j,i] > 0 (predator gain), the conversion efficiency e = A[j,i]/|A[i,j]|
is preserved by applying the same multiplicative noise to both
coefficients. Diagonal (self-regulation) terms are perturbed
independently. This enforces thermodynamic consistency: energy
conversion bounds cannot be violated by the perturbation.

Returns a DataFrame with: `step`, `eigenvalue_mean`,
`eigenvalue_std`, `eigenvalue_q05`, `eigenvalue_q95`.
"""
function spectral_sensitivity(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real},
    removal_sequence::Vector{Int};
    n_samples::Int = 100,
    perturbation::Float64 = 0.1,
    rng::Union{AbstractRNG,Nothing} = nothing
)
    _rng = rng === nothing ? MersenneTwister(42) : rng
    n = nspecies(fw)

    # Identify predation pairs: (i,j) where A[i,j]<0 and A[j,i]>0
    pairs = Tuple{Int,Int}[]
    paired = Set{Tuple{Int,Int}}()
    for i in 1:n, j in 1:n
        i == j && continue
        if A[i, j] < 0 && A[j, i] > 0 &&
           !((i, j) in paired) && !((j, i) in paired)
            push!(pairs, (i, j))
            push!(paired, (i, j))
            push!(paired, (j, i))
        end
    end

    # Run nominal trajectory
    nominal = spectral_trajectory(
        fw, A, r, removal_sequence;
        enforce_feasibility=true
    )
    n_steps = nrow(nominal)

    # Collect samples
    all_eig = zeros(n_samples, n_steps)

    for s in 1:n_samples
        A_pert = Float64.(copy(A))

        # Paired perturbation: same noise factor for both
        # A[i,j] and A[j,i] in each predation pair
        for (i, j) in pairs
            noise_factor = 1.0 + perturbation * randn(_rng)
            noise_factor = max(noise_factor, 0.1)  # prevent sign flip
            A_pert[i, j] = A[i, j] * noise_factor  # prey loss
            A_pert[j, i] = A[j, i] * noise_factor  # pred gain
        end

        # Diagonal: perturb independently
        for i in 1:n
            if A[i, i] != 0
                noise_factor = 1.0 + perturbation * randn(_rng)
                A_pert[i, i] = A[i, i] * noise_factor
                if A[i, i] < 0
                    A_pert[i, i] = min(A_pert[i, i], -1e-6)
                end
            end
        end

        traj = spectral_trajectory(
            fw, A_pert, r, removal_sequence;
            enforce_feasibility=true
        )

        # Match steps
        for (j, step) in enumerate(nominal.step)
            row = findfirst(==(step), traj.step)
            if row !== nothing
                all_eig[s, j] = traj.dominant_eigenvalue_real[row]
            else
                all_eig[s, j] = NaN
            end
        end
    end

    # Compute statistics
    eig_mean = Float64[]
    eig_std = Float64[]
    eig_q05 = Float64[]
    eig_q95 = Float64[]

    for j in 1:n_steps
        col = filter(!isnan, all_eig[:, j])
        if isempty(col)
            push!(eig_mean, NaN)
            push!(eig_std, NaN)
            push!(eig_q05, NaN)
            push!(eig_q95, NaN)
        else
            push!(eig_mean, mean(col))
            push!(eig_std, std(col))
            sorted = sort(col)
            n_valid = length(sorted)
            push!(eig_q05, sorted[max(1, round(Int, 0.05 * n_valid))])
            push!(eig_q95, sorted[min(n_valid, round(Int, 0.95 * n_valid))])
        end
    end

    return DataFrame(
        step = nominal.step,
        eigenvalue_mean = eig_mean,
        eigenvalue_std = eig_std,
        eigenvalue_q05 = eig_q05,
        eigenvalue_q95 = eig_q95
    )
end
