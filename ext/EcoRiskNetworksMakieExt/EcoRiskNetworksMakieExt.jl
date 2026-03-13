module EcoRiskNetworksMakieExt

using EcoRiskNetworks
using CairoMakie
using GraphMakie
using NetworkLayout
using Graphs
using Statistics
using LinearAlgebra

"""
    plot_foodweb(fw; kcore_coloring=true, highlight_species=Int[])

Plot a food web as a network diagram with optional k-core coloring
and species highlighting.
"""
function EcoRiskNetworks.plot_foodweb(
    fw::FoodWeb;
    kcore_coloring::Bool = true,
    highlight_species::Vector{Int} = Int[]
)
    n = nspecies(fw)
    g_undir = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g_undir, s, d)
    end

    core_nums = Graphs.core_number(g_undir)
    max_core = maximum(core_nums)

    node_sizes = [3.0 + 5.0 * log(1 + degree(g_undir, v))
                  for v in 1:n]

    node_colors = if kcore_coloring
        [core_nums[v] / max(max_core, 1) for v in 1:n]
    else
        fill(0.5, n)
    end

    node_stroke = [v in highlight_species ?
        colorant"#FF0000" : colorant"#FFFFFF00" for v in 1:n]
    node_sw = [v in highlight_species ? 1.5 : 0.0
               for v in 1:n]

    fig = Figure(size = (800, 700))
    ax = Axis(fig[1, 1];
        title = isempty(fw.site_name) ? "Food Web" :
            fw.site_name,
        aspect = DataAspect())
    hidedecorations!(ax)
    hidespines!(ax)

    graphplot!(ax, g_undir;
        layout = Stress(),
        node_size = node_sizes,
        node_color = node_colors,
        node_attr = (colormap = :viridis, colorrange = (0, 1)),
        node_strokecolor = node_stroke,
        node_strokewidth = node_sw,
        edge_color = (colorant"#CCCCCC", 0.15),
        edge_width = 0.3)

    if kcore_coloring
        Colorbar(fig[1, 2]; colormap = :viridis,
            label = "K-core Shell (normalized)",
            limits = (0, 1))
    end

    return fig
end

"""
    plot_robustness(curves; strategies=[:random,:degree,:betweenness,:kcore])

Plot robustness curves from a Dict{String,DataFrame}.
"""
function EcoRiskNetworks.plot_robustness(
    curves::Dict{String,DataFrame};
    strategies::Vector{Symbol} = [:random, :degree,
        :betweenness, :kcore]
)
    strat_colors = Dict(
        "random" => colorant"#999999",
        "kcore" => colorant"#009E73",
        "degree" => colorant"#0072B2",
        "betweenness" => colorant"#D55E00",
    )

    fig = Figure(size = (800, 500))
    ax = Axis(fig[1, 1];
        xlabel = "Fraction Removed",
        ylabel = "Largest Component Fraction",
        title = "Robustness Under Sequential Removal",
        limits = (0, 1, 0, 1))
    hlines!(ax, [0.5]; color = :black, linestyle = :dash,
        linewidth = 0.5)

    for strat in String.(strategies)
        haskey(curves, strat) || continue
        df = curves[strat]
        c = get(strat_colors, strat, colorant"#000000")
        lines!(ax, df.fraction_removed, df.metric_value;
            color = c, linewidth = 2.0, label = strat)
    end
    axislegend(ax; position = :lb)

    return fig
end

"""
    plot_spectral_trajectory(traj; smooth_window=5)

Plot spectral trajectory with smoothing and instability shading.
"""
function EcoRiskNetworks.plot_spectral_trajectory(
    traj::DataFrame;
    smooth_window::Int = 5
)
    fig = Figure(size = (800, 500))
    ax = Axis(fig[1, 1];
        xlabel = "Removal Step",
        ylabel = "Dominant Eigenvalue (Real Part)",
        title = "Spectral Trajectory")

    hspan!(ax, 0.0, 1.0; color = (colorant"#FF0000", 0.08))
    hlines!(ax, [0.0]; color = :red, linestyle = :dash,
        linewidth = 1.5, label = "Stability Boundary")

    function rolling_mean(x, w)
        n = length(x)
        result = similar(x, Float64)
        for i in 1:n
            lo = max(1, i - w ÷ 2)
            hi = min(n, i + w ÷ 2)
            result[i] = mean(x[lo:hi])
        end
        return result
    end

    if hasproperty(traj, :site)
        site_colors = Dict(
            "Cayman" => colorant"#E69F00",
            "Cuba" => colorant"#56B4E9",
            "Jamaica" => colorant"#009E73",
        )
        for site in unique(traj.site)
            sub = filter(:site => ==(site), traj)
            c = get(site_colors, site, colorant"#000000")
            lines!(ax, sub.step,
                sub.dominant_eigenvalue_real;
                color = (c, 0.3), linewidth = 0.8)
            smoothed = rolling_mean(
                sub.dominant_eigenvalue_real, smooth_window
            )
            lines!(ax, sub.step, smoothed;
                color = c, linewidth = 2.5, label = site)
        end
    else
        lines!(ax, traj.step,
            traj.dominant_eigenvalue_real;
            color = (colorant"#0072B2", 0.3), linewidth = 0.8)
        smoothed = rolling_mean(
            traj.dominant_eigenvalue_real, smooth_window
        )
        lines!(ax, traj.step, smoothed;
            color = colorant"#0072B2", linewidth = 2.5)
    end
    axislegend(ax; position = :lt)

    return fig
end

"""
    plot_synthesis_grid(results)

Plot cross-scale synthesis as a quadrant scatter plot.
"""
function EcoRiskNetworks.plot_synthesis_grid(
    results::Vector{SynthesisResult}
)
    fig = Figure(size = (800, 600))
    ax = Axis(fig[1, 1];
        xlabel = "Regional Centrality",
        ylabel = "Local Fragility",
        title = "Cross-Scale Risk Classification")

    vlines!(ax, [0.5]; color = :gray70, linestyle = :dash)
    hlines!(ax, [0.0]; color = :gray70, linestyle = :dash)

    cat_colors = Dict(
        :fragile_central => colorant"#D55E00",
        :fragile_peripheral => colorant"#E69F00",
        :robust_central => colorant"#0072B2",
        :robust_peripheral => colorant"#009E73",
    )

    for r in results
        c = get(cat_colors, r.category, colorant"#999999")
        scatter!(ax, [r.centrality], [r.fragility];
            color = c, markersize = 20,
            label = replace(string(r.category), "_" => " "))
        text!(ax, r.centrality, r.fragility;
            text = " " * r.unit_id,
            fontsize = 10, align = (:left, :center))
    end

    axislegend(ax; position = :lt, unique = true)
    return fig
end

end # module
