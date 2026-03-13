# 05_spectral_tipping.jl — Scale I: Spectral dynamics and silent catastrophe
#
# Experiment 3: Track Jacobian eigenvalues through species removal
# Demonstrates: eigenvalue crosses zero (instability) before traditional EWS triggers
# Produces: results/spectral_trajectories.csv

using EcoRiskNetworks
using JLD2
using DataFrames
using CSV
using Random
using LinearAlgebra
using Statistics

const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")
const RES_DIR = joinpath(@__DIR__, "..", "results")

mkpath(RES_DIR)

# --- Load data ---

food_webs = load(joinpath(PROC_DIR, "food_webs.jld2"), "food_webs")

# --- Build Lotka-Volterra parameters ---
# Use a simplified parameterization for the 265-guild food web

println("Running spectral tipping point analysis...")

rng = MersenneTwister(42)

all_trajectories = DataFrame()

for fw in food_webs
    n = nspecies(fw)
    println("\n  $(fw.site_name) ($n species):")

    # Construct interaction matrix from adjacency
    # A[i,j] < 0 if j is a predator of i (prey loses)
    # A[i,j] > 0 if j is a prey of i (predator gains)
    # Diagonal: self-regulation
    A = zeros(n, n)
    adj = Matrix(fw.adjacency)

    for i in 1:n, j in 1:n
        if adj[i, j] == 1  # i is consumed by j
            A[i, j] = -0.1 * (0.5 + rand(rng))  # predation loss for prey
            A[j, i] = 0.05 * (0.5 + rand(rng))   # energy gain for predator
        end
    end
    # Self-regulation (carrying capacity)
    for i in 1:n
        A[i, i] = -1.0 - 0.5 * rand(rng)
    end

    # Growth rates: positive for basal species, negative for top predators
    r = zeros(n)
    for i in 1:n
        n_prey = sum(adj[:, i])  # i eats these (incoming to i as predator)
        n_pred = sum(adj[i, :])  # these eat i (outgoing from i as prey)
        if n_prey == 0 && n_pred == 0
            r[i] = 0.5 + rand(rng)  # isolated: moderate growth
        elseif sum(adj[:, i]) == 0  # no incoming = basal (but note adj is prey→pred)
            # Actually adj[i,j]=1 means i consumed by j
            # So species with no column entries eating it are... let me reconsider
            # adj[i,j]=1: i→j (i consumed by j, j eats i)
            # Prey of species i: those j where adj[j,i]=1 (j is consumed by i)
            # Predators of species i: those j where adj[i,j]=1 (i is consumed by j)
            prey_count = sum(adj[:, i])  # species consumed by i
            pred_count = sum(adj[i, :])  # species that eat i

            if prey_count == 0  # basal species (no prey)
                r[i] = 1.0 + rand(rng)
            else
                r[i] = 0.1 * (0.5 + rand(rng))
            end
        else
            r[i] = 0.5 * (0.5 + rand(rng))
        end
    end

    # Compute equilibrium
    println("    Computing LV equilibrium...")
    xstar = solve_equilibrium_lv(A, r)
    n_feasible = count(x -> x > 0, xstar)
    println("    Feasible species: $n_feasible / $n")

    # Use only a subset for tractable spectral analysis
    # Take the top 30 most-connected species
    total_degree = [sum(adj[i, :]) + sum(adj[:, i]) for i in 1:n]
    top_idx = sortperm(total_degree, rev=true)[1:min(30, n)]
    sort!(top_idx)

    A_sub = A[top_idx, top_idx]
    r_sub = r[top_idx]

    # Create sub-food-web
    adj_sub = adj[top_idx, top_idx]
    names_sub = fw.species_names[top_idx]
    fw_sub = FoodWeb(adj_sub, names_sub; site_name=fw.site_name)

    # Removal sequence: remove by ascending equilibrium abundance
    xstar_sub = solve_equilibrium_lv(A_sub, r_sub)
    removal_order = sortperm(abs.(xstar_sub))  # remove rarest first

    println("    Computing spectral trajectory ($(length(top_idx)) species)...")
    traj = spectral_trajectory(fw_sub, A_sub, r_sub, removal_order)
    traj.site .= fw.site_name

    # Find zero-crossing
    cross_idx = findfirst(traj.dominant_eigenvalue_real .> 0)
    if cross_idx !== nothing
        println("    Zero-crossing at step $(traj.step[cross_idx]) " *
                "($(traj.species_removed[cross_idx]) removed)")
    else
        println("    No zero-crossing detected")
    end

    append!(all_trajectories, traj)
end

CSV.write(joinpath(RES_DIR, "spectral_trajectories.csv"), all_trajectories)
println("\nResults saved to results/spectral_trajectories.csv")
println("\nPhase 4 complete.")
