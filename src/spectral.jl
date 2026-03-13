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
                   equilibrium=nothing, carrying_capacities=nothing)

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
    carrying_capacities::Union{Nothing,AbstractVector{<:Real}} = nothing
)
    n = nspecies(fw)
    @assert size(A) == (n, n) "Interaction matrix must match species count"
    @assert length(r) == n "Growth rates must match species count"

    xstar = if equilibrium !== nothing
        Float64.(equilibrium)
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
    solve_equilibrium_lv(A, r)

Analytical Lotka-Volterra equilibrium: x* = -A⁻¹r.
Warns if any equilibrium abundances are negative (infeasible).
"""
function solve_equilibrium_lv(
    A::AbstractMatrix{<:Real},
    r::AbstractVector{<:Real}
)
    xstar = -A \ r
    if any(x -> x < 0, xstar)
        @warn "LV equilibrium has negative abundances (infeasible). Consider numerical solver."
    end
    return Float64.(xstar)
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
                        equilibrium=nothing)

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
    equilibrium::Union{Nothing,AbstractVector{<:Real}} = nothing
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
    xstar = equilibrium !== nothing ? Float64.(equilibrium) : solve_equilibrium_lv(A_work, r_work)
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
        xstar_sub = solve_equilibrium_lv(A_sub, r_sub)
        J_sub = diagm(xstar_sub) * A_sub
        dom = sort(eigvals(J_sub), by = real, rev = true)[1]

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
            push!(skewnesses, mean(((segment .- μ) ./ σ) .^ 3))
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
