"""
Cross-scale synthesis — combining local fragility with regional centrality.
"""

"""
    fragility_index(metrics::Dict{String,Float64};
                    weights=nothing)

Compute composite local fragility score from component metrics.
Single-site mode: raw weighted sum (un-normalized). For cross-site
comparison, use the multi-site method which z-scores across sites.

Higher = more fragile.

Default metrics and weights:
- `"connectance"` → -1 (lower connectance = more fragile)
- `"modularity"` → -1 (higher modularity = more buffered, less fragile)
- `"R50_random"` → -1 (lower R₅₀ = more fragile)
- `"algebraic_connectivity"` → -1 (lower = more fragile)
"""
function fragility_index(
    metrics::Dict{String,Float64};
    weights::Union{Nothing,Dict{String,Float64}} = nothing
)
    default_weights = Dict(
        "connectance" => -1.0,
        "modularity" => -1.0,
        "R50_random" => -1.0,
        "algebraic_connectivity" => -1.0
    )
    w = weights === nothing ? default_weights : weights

    score = 0.0
    n = 0
    for (k, wt) in w
        if haskey(metrics, k)
            score += wt * metrics[k]
            n += 1
        end
    end
    n == 0 && return 0.0
    return score / n
end

"""
    fragility_index(all_metrics::Vector{Dict{String,Float64}};
                    weights=nothing, min_sites=5)

Multi-site fragility index with z-scoring across sites.
Each metric is standardized to mean=0, std=1 across sites before
computing the weighted sum. This ensures metrics on different scales
(e.g., connectance ∈ [0,1] vs algebraic_connectivity ∈ [0,n])
are comparable.

When the number of sites is below `min_sites` (default 5), z-scoring
is unreliable (unstable variance estimates). In this case, falls back
to rank-percentile normalization: each metric is replaced by its
quantile rank ∈ [0,1] across sites, then weighted.

Returns a vector of fragility scores, one per site.
"""
function fragility_index(
    all_metrics::Vector{Dict{String,Float64}};
    weights::Union{Nothing,Dict{String,Float64}} = nothing,
    min_sites::Int = 5
)
    default_weights = Dict(
        "connectance" => -1.0,
        "modularity" => -1.0,
        "R50_random" => -1.0,
        "algebraic_connectivity" => -1.0
    )
    w = weights === nothing ? default_weights : weights

    n_sites = length(all_metrics)
    n_sites == 0 && return Float64[]

    # Collect all metric keys that appear in at least one site
    metric_keys = String[]
    for k in keys(w)
        if any(haskey(m, k) for m in all_metrics)
            push!(metric_keys, k)
        end
    end

    isempty(metric_keys) && return zeros(n_sites)

    if n_sites >= min_sites
        # Z-score normalization (sufficient sample size)
        μ = Dict{String,Float64}()
        σ = Dict{String,Float64}()
        for k in metric_keys
            vals = Float64[get(m, k, 0.0) for m in all_metrics]
            μ[k] = mean(vals)
            σ[k] = std(vals)
        end

        scores = zeros(n_sites)
        for (i, m) in enumerate(all_metrics)
            s = 0.0
            n_used = 0
            for k in metric_keys
                v = get(m, k, 0.0)
                z = σ[k] > 0 ? (v - μ[k]) / σ[k] : 0.0
                s += w[k] * z
                n_used += 1
            end
            scores[i] = n_used > 0 ? s / n_used : 0.0
        end
        return scores
    else
        # Rank-percentile fallback for small N
        # Each metric → quantile rank in [0,1] (with tie averaging),
        # then weighted. Uses _rank_normalize from connectivity.jl.
        scores = zeros(n_sites)
        for k in metric_keys
            vals = Float64[get(m, k, 0.0) for m in all_metrics]
            percentiles = _rank_normalize(vals)
            for i in 1:n_sites
                scores[i] += w[k] * percentiles[i]
            end
        end
        n_k = length(metric_keys)
        return n_k > 0 ? scores ./ n_k : scores
    end
end

"""
    centrality_index(cn::ConnectivityNetwork, node::Int;
                     weights=nothing)

Composite regional centrality score combining source strength,
sink dependence, and stepping stone value.
"""
function centrality_index(
    cn::ConnectivityNetwork,
    node::Int;
    weights::Union{Nothing,Dict{String,Float64}} = nothing
)
    default_weights = Dict(
        "source" => 1.0,
        "sink" => 1.0,
        "stepping_stone" => 1.5
    )
    w = weights === nothing ? default_weights : weights

    vals = Dict(
        "source" => source_strength(cn, node),
        "sink" => sink_dependence(cn, node),
        "stepping_stone" => stepping_stone_value(cn)[node]
    )

    score = 0.0
    total_w = 0.0
    for (k, wt) in w
        if haskey(vals, k)
            score += wt * vals[k]
            total_w += abs(wt)
        end
    end
    total_w == 0 && return 0.0
    return score / total_w
end

"""
    cross_scale_category(fragility, centrality;
                         fragility_threshold=0.0,
                         centrality_threshold=0.5)

Categorize a site based on fragility and centrality scores.

Returns one of:
- `:fragile_central` — highest concern (fragile + well-connected)
- `:fragile_peripheral` — locally vulnerable, regionally isolated
- `:robust_central` — buffer/keystone (resilient + well-connected)
- `:robust_peripheral` — low concern
"""
function cross_scale_category(
    fragility::Float64,
    centrality::Float64;
    fragility_threshold::Float64 = 0.0,
    centrality_threshold::Float64 = 0.5
)
    is_fragile = fragility > fragility_threshold
    is_central = centrality > centrality_threshold

    if is_fragile && is_central
        return :fragile_central
    elseif is_fragile && !is_central
        return :fragile_peripheral
    elseif !is_fragile && is_central
        return :robust_central
    else
        return :robust_peripheral
    end
end

"""
    synthesis_table(food_webs, cn, site_to_unit;
                    fragility_weights=nothing, centrality_weights=nothing,
                    fragility_threshold=0.0, centrality_threshold=0.5,
                    nrandom=50, precomputed_r50=nothing)

Produce a cross-scale synthesis using z-scored fragility (two-pass).

# Arguments
- `food_webs` — vector of `FoodWeb` objects
- `cn` — `ConnectivityNetwork`
- `site_to_unit` — Dict mapping site names to unit indices in `cn`
- `nrandom` — number of random removal replicates for R₅₀
- `precomputed_r50` — Dict mapping site names to precomputed R₅₀ values
"""
function synthesis_table(
    food_webs::Vector{FoodWeb},
    cn::ConnectivityNetwork,
    site_to_unit::Dict{String,Int};
    fragility_weights::Union{Nothing,Dict{String,Float64}} = nothing,
    centrality_weights::Union{Nothing,Dict{String,Float64}} = nothing,
    fragility_threshold::Float64 = 0.0,
    centrality_threshold::Float64 = 0.5,
    nrandom::Int = 50,
    precomputed_r50::Union{Nothing,Dict{String,Float64}} = nothing
)
    # Pass 1: Collect all site metrics
    site_metrics = Dict{String,Float64}[]
    site_indices = Int[]
    site_fws = FoodWeb[]

    for fw in food_webs
        unit_idx = get(site_to_unit, fw.site_name, nothing)
        unit_idx === nothing && continue

        c = connectance(fw)
        mod_result = modularity_score(fw)
        ac = algebraic_connectivity(fw)

        r50 = if precomputed_r50 !== nothing &&
                  haskey(precomputed_r50, fw.site_name)
            precomputed_r50[fw.site_name]
        else
            random_curve = sequential_removal(
                fw, RandomRemoval();
                rng = MersenneTwister(42)
            )
            # Average over nrandom replicates
            if nrandom > 1
                r50_vals = Float64[]
                for rep in 1:nrandom
                    rc = sequential_removal(
                        fw, RandomRemoval();
                        rng = MersenneTwister(42 + rep)
                    )
                    push!(r50_vals, collapse_threshold(rc))
                end
                mean(r50_vals)
            else
                collapse_threshold(random_curve)
            end
        end

        local_metrics = Dict(
            "connectance" => c,
            "modularity" => mod_result.modularity,
            "algebraic_connectivity" => ac,
            "R50_random" => r50
        )

        push!(site_metrics, local_metrics)
        push!(site_indices, unit_idx)
        push!(site_fws, fw)
    end

    isempty(site_metrics) && return SynthesisResult[]

    # Pass 2: Z-scored fragility across all sites
    frag_scores = fragility_index(
        site_metrics; weights=fragility_weights
    )

    # Build results
    rows = SynthesisResult[]
    for (i, (fw, unit_idx, metrics)) in enumerate(
        zip(site_fws, site_indices, site_metrics)
    )
        frag = frag_scores[i]
        cent = centrality_index(
            cn, unit_idx; weights=centrality_weights
        )
        cat = cross_scale_category(
            frag, cent;
            fragility_threshold=fragility_threshold,
            centrality_threshold=centrality_threshold
        )

        all_metrics = merge(metrics, Dict(
            "source_strength" => source_strength(cn, unit_idx),
            "sink_dependence" => sink_dependence(cn, unit_idx),
            "stepping_stone" => stepping_stone_value(cn)[unit_idx],
            "fragility" => frag,
            "centrality" => cent
        ))

        push!(rows, SynthesisResult(
            cn.unit_ids[unit_idx], frag, cent, cat, all_metrics
        ))
    end

    return rows
end
