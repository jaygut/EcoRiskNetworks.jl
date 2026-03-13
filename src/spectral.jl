"""
Spectral dynamics — Jacobian analysis, stability, and early warning signals.
"""

"""
    CommunityJacobian

Community matrix (Jacobian) at equilibrium.

# Fields
- `matrix::Matrix{Float64}` — the Jacobian matrix
- `species_names::Vector{String}` — species labels
- `equilibrium::Vector{Float64}` — equilibrium abundances
"""
struct CommunityJacobian
    matrix::Matrix{Float64}
    species_names::Vector{String}
    equilibrium::Vector{Float64}
end

"""
    build_jacobian(fw, interaction_matrix, growth_rates;
                   equilibrium=nothing, carrying_capacities=nothing,
                   enforce_feasibility=false)

Build a community Jacobian from a food web and Lotka-Volterra parameters.

If `equilibrium` is not provided, computes analytical LV equilibrium via
`solve_equilibrium_lv`.

The Jacobian J is computed as: `J[i,j] = A[i,j] * x*[i]` for i ≠ j,
and `J[i,i] = r[i] + sum(A[i,:] .* x*) + A[i,i] * x*[i]` for
generalized LV.
"""
function build_jacobian(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real};
    equilibrium::Union{Nothing,AbstractVector{<:Real}} = nothing,
    carrying_capacities::Union{Nothing,AbstractVector{<:Real}} = nothing,
    enforce_feasibility::Bool = false
)
    n = nspecies(fw)
    @assert size(A) == (n, n) "Interaction matrix must match species count"
    @assert length(r) == n "Growth rates must match species count"

    xstar = if equilibrium !== nothing
        Float64.(equilibrium)
    elseif enforce_feasibility
        solve_equilibrium_lv(A, r;
            enforce_feasibility=true).equilibrium
    else
        solve_equilibrium_lv(A, r)
    end

    # Jacobian of dx/dt = x .* (r + A*x) at x*
    # J[i,j] = δ_{ij} * (r[i] + (A*x*)[i]) + x*[i] * A[i,j]
    # At equilibrium r[i] + (A*x*)[i] = 0, so:
    # J[i,j] = x*[i] * A[i,j]
    J = zeros(n, n)
    for i in 1:n
        for j in 1:n
            J[i, j] = xstar[i] * A[i, j]
        end
    end

    return CommunityJacobian(J, fw.species_names, xstar)
end

"""
    solve_equilibrium_lv(A, r; enforce_feasibility=false)

Analytical Lotka-Volterra equilibrium: x* = -A⁻¹r.

When `enforce_feasibility=true`, iteratively removes species with
negative equilibrium abundances: sets them to zero, removes their
rows/cols, re-solves. Returns a named tuple `(equilibrium, surviving)`
where `equilibrium` is the full-length vector (zeros for extinct
species) and `surviving` is the vector of surviving indices.

When `enforce_feasibility=false` (default), returns just the
equilibrium vector (backward compatible) and warns if infeasible.
"""
function solve_equilibrium_lv(
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real};
    enforce_feasibility::Bool = false
)
    if !enforce_feasibility
        xstar = -A \ r
        if any(x -> x < 0, xstar)
            @warn "LV equilibrium has negative abundances " *
                  "(infeasible). Consider enforce_feasibility=true."
        end
        return Float64.(xstar)
    end

    # Iterative feasibility enforcement
    n = size(A, 1)
    surviving = collect(1:n)
    A_work = Float64.(Matrix(A))
    r_work = Float64.(Vector(r))

    max_iter = n  # at most remove all species
    for _ in 1:max_iter
        length(surviving) == 0 && break

        A_sub = A_work[surviving, surviving]
        r_sub = r_work[surviving]

        xstar_sub = -A_sub \ r_sub

        neg_idx = findall(x -> x < 0, xstar_sub)
        if isempty(neg_idx)
            # All feasible — build full vector
            xfull = zeros(n)
            for (i, si) in enumerate(surviving)
                xfull[si] = xstar_sub[i]
            end
            return (equilibrium=xfull, surviving=surviving)
        end

        # Remove species with negative abundances
        to_remove = Set(surviving[neg_idx])
        surviving = filter(s -> !(s in to_remove), surviving)
    end

    # All species extinct
    return (equilibrium=zeros(n), surviving=Int[])
end

"""
    parameterize_lv(fw::FoodWeb;
        attack_rate=0.5, conversion_efficiency=0.45,
        self_regulation=-1.0, basal_growth=1.0, rng=nothing)

Literature-grounded Lotka-Volterra parameterization based on
Yodzis & Innes 1992 / Brose et al. 2006 allometric ranges.

Returns `(A, r)` where `A` is the interaction matrix and `r` is the
growth rate vector.

- Basal species (no prey): `r[i] = basal_growth`
- Consumer species: `r[i] = -0.1 * basal_growth` (metabolic loss)
- Predation: `A[prey, pred] = -attack_rate`, `A[pred, prey] =
  attack_rate * conversion_efficiency`
- Self-regulation: `A[i, i] = self_regulation` for all species
- Small random perturbation (±10%) on interaction strengths
  when `rng` is provided
"""
function parameterize_lv(
    fw::FoodWeb;
    attack_rate::Float64 = 0.5,
    conversion_efficiency::Float64 = 0.45,
    self_regulation::Float64 = -1.0,
    basal_growth::Float64 = 1.0,
    rng::Union{AbstractRNG,Nothing} = nothing
)
    n = nspecies(fw)
    adj = Matrix(fw.adjacency)

    A = zeros(n, n)
    r = zeros(n)

    # Identify basal species (no prey = no incoming edges as predator)
    # adj[i,j]=1 means i consumed by j. prey of species i: those j
    # where adj[j,i]=1
    is_basal = Bool[sum(adj[:, i]) == 0 for i in 1:n]

    # Growth rates
    for i in 1:n
        if is_basal[i]
            r[i] = basal_growth
        else
            r[i] = -0.1 * basal_growth
        end
    end

    # Self-regulation
    for i in 1:n
        A[i, i] = self_regulation
    end

    # Trophic interactions
    for i in 1:n, j in 1:n
        if adj[i, j] == 1  # i consumed by j
            noise = rng !== nothing ?
                (0.9 + 0.2 * rand(rng)) : 1.0
            A[i, j] = -attack_rate * noise  # prey loss
            A[j, i] = attack_rate *
                conversion_efficiency * noise  # pred gain
        end
    end

    return (A=A, r=r)
end

"""
    jacobian_eigenvalues(J::CommunityJacobian)

Compute eigenvalues of the Jacobian, sorted by real part (descending).
"""
function jacobian_eigenvalues(J::CommunityJacobian)
    evals = eigvals(J.matrix)
    return sort(evals, by = real, rev = true)
end

"""
    dominant_eigenvalue(J::CommunityJacobian)

The eigenvalue with the largest real part (closest to instability).
"""
function dominant_eigenvalue(J::CommunityJacobian)
    return jacobian_eigenvalues(J)[1]
end

"""
    is_stable(J::CommunityJacobian; tol=1e-10)

Check if all eigenvalues have negative real parts (stable equilibrium).
"""
function is_stable(J::CommunityJacobian; tol::Float64 = 1e-10)
    return all(e -> real(e) < tol, eigvals(J.matrix))
end

"""
    spectral_trajectory(fw, A, r, removal_sequence;
                        equilibrium=nothing,
                        enforce_feasibility=true)

Track the dominant eigenvalue through sequential species removal.

Returns a DataFrame with columns:
- `step` — removal step (0 = intact)
- `species_removed` — name of species removed at this step
- `dominant_eigenvalue_real` — real part of dominant eigenvalue
- `dominant_eigenvalue_imag` — imaginary part
- `n_species` — remaining species count
"""
function spectral_trajectory(
    fw::FoodWeb,
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real},
    removal_sequence::Vector{Int};
    equilibrium::Union{Nothing,AbstractVector{<:Real}} = nothing,
    enforce_feasibility::Bool = true
)
    n = nspecies(fw)
    remaining = collect(1:n)

    A_work = Float64.(copy(A))
    r_work = Float64.(copy(r))

    steps = Int[0]
    names = String[""]
    dom_real = Float64[]
    dom_imag = Float64[]
    n_sp = Int[n]

    # Initial Jacobian
    xstar = if equilibrium !== nothing
        Float64.(equilibrium)
    elseif enforce_feasibility
        result = solve_equilibrium_lv(
            A_work, r_work; enforce_feasibility=true
        )
        result.equilibrium
    else
        solve_equilibrium_lv(A_work, r_work)
    end
    J_mat = diagm(xstar) * A_work
    dom = sort(eigvals(J_mat), by = real, rev = true)[1]
    push!(dom_real, real(dom))
    push!(dom_imag, imag(dom))

    for (step, sp_idx) in enumerate(removal_sequence)
        # Find position in current remaining set
        pos = findfirst(==(sp_idx), remaining)
        pos === nothing && continue

        # Remove species
        deleteat!(remaining, pos)
        nr = length(remaining)
        nr == 0 && break

        # Subset matrices
        A_sub = A_work[remaining, remaining]
        r_sub = r_work[remaining]

        # Recompute equilibrium and Jacobian
        if enforce_feasibility
            result = solve_equilibrium_lv(
                A_sub, r_sub; enforce_feasibility=true
            )
            xstar_sub = result.equilibrium[
                1:length(remaining)]
            # Use only surviving species values
            # (result already has correct length for
            # the subsystem)
            xstar_sub = zeros(nr)
            for (i, si) in enumerate(result.surviving)
                xstar_sub[si] = result.equilibrium[si]
            end
        else
            xstar_sub = solve_equilibrium_lv(A_sub, r_sub)
        end
        J_sub = diagm(xstar_sub) * A_sub
        dom = sort(
            eigvals(J_sub), by = real, rev = true
        )[1]

        push!(steps, step)
        push!(names, fw.species_names[sp_idx])
        push!(dom_real, real(dom))
        push!(dom_imag, imag(dom))
        push!(n_sp, nr)
    end

    return DataFrame(
        step = steps,
        species_removed = names,
        dominant_eigenvalue_real = dom_real,
        dominant_eigenvalue_imag = dom_imag,
        n_species = n_sp
    )
end

"""
    early_warning_signals(timeseries::Vector{Float64}; window=nothing)

Compute early warning signals on a timeseries:
- variance (rolling)
- lag-1 autocorrelation
- skewness
- return rate (inverse of dominant eigenvalue)
"""
function early_warning_signals(
    ts::AbstractVector{<:Real};
    window::Union{Nothing,Int} = nothing
)
    n = length(ts)
    w = window === nothing ? max(n ÷ 4, 3) : window

    variances = Float64[]
    autocorrs = Float64[]
    skewnesses = Float64[]

    for i in w:n
        segment = Float64.(ts[i-w+1:i])
        push!(variances, var(segment))

        # Lag-1 autocorrelation
        if w > 1
            x1 = segment[1:end-1]
            x2 = segment[2:end]
            μ = mean(segment)
            num = mean((x1 .- μ) .* (x2 .- μ))
            den = var(segment)
            push!(autocorrs, den > 0 ? num / den : 0.0)
        else
            push!(autocorrs, 0.0)
        end

        # Skewness
        μ = mean(segment)
        σ = std(segment)
        if σ > 0
            push!(skewnesses,
                mean(((segment .- μ) ./ σ) .^ 3))
        else
            push!(skewnesses, 0.0)
        end
    end

    return DataFrame(
        index = collect(w:n),
        variance = variances,
        autocorrelation = autocorrs,
        skewness = skewnesses
    )
end
