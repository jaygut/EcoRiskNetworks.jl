# 08_make_figures.jl — Generate all 11 publication-quality figures
#
# Produces: figures/fig{01-11}_{name}.{png,pdf}

using CairoMakie
using CSV
using DataFrames
using Statistics
using Graphs
using GraphMakie
using NetworkLayout
using LinearAlgebra

const RES_DIR = joinpath(@__DIR__, "..", "results")
const FIG_DIR = joinpath(@__DIR__, "..", "figures")

mkpath(FIG_DIR)

# --- Publication theme — LARGE readable fonts ---
# All text must be legible at 1× zoom in a Word document

pub_theme = Theme(
    fontsize = 18,
    Axis = (
        xlabelsize = 20,
        ylabelsize = 20,
        titlesize = 22,
        xticklabelsize = 16,
        yticklabelsize = 16,
        xgridvisible = false,
        ygridvisible = false,
        spinewidth = 1.5,
        xtickwidth = 1.2,
        ytickwidth = 1.2,
        xticksize = 6,
        yticksize = 6,
    ),
    Legend = (
        labelsize = 16,
        titlesize = 18,
        framevisible = true,
        padding = (8, 8, 6, 6),
    ),
    Colorbar = (
        labelsize = 18,
        ticklabelsize = 14,
    ),
)
set_theme!(pub_theme)

# --- Color palettes (Okabe-Ito colorblind-safe) ---

const SITE_COLORS = Dict(
    "Cayman" => colorant"#E69F00",
    "Cuba" => colorant"#56B4E9",
    "Jamaica" => colorant"#009E73",
)

const ROLE_COLORS = Dict(
    "strong_source" => colorant"#0072B2",
    "strong_sink" => colorant"#D55E00",
    "stepping_stone" => colorant"#E69F00",
    "mixed" => colorant"#CC79A7",
    "isolated" => colorant"#999999",
)

const STRATEGY_COLORS = Dict(
    "random" => colorant"#999999",
    "kcore" => colorant"#009E73",
    "degree" => colorant"#0072B2",
    "betweenness" => colorant"#D55E00",
)

site_color(s) = get(SITE_COLORS, s, colorant"#000000")
role_color(r) = get(ROLE_COLORS, r, colorant"#999999")
strat_color(s) = get(STRATEGY_COLORS, s, colorant"#000000")

function save_fig(fig, name)
    save(joinpath(FIG_DIR, "$(name).png"), fig, px_per_unit=4)
    save(joinpath(FIG_DIR, "$(name).pdf"), fig)
    println("  Saved $(name).{png,pdf}")
end

# ===================================================================
# Figure 1: Structural Profiles — grouped horizontal bars (2×2 grid)
# ===================================================================

println("Generating Figure 1: Structural profiles...")
metrics = CSV.read(joinpath(RES_DIR, "local_metrics.csv"), DataFrame)

fig1 = Figure(size = (1200, 800))

metric_cols = ["connectance", "max_kcore", "mean_in_degree",
               "max_betweenness"]
metric_labels = ["Connectance", "Max K-core Shell",
                 "Mean In-degree", "Max Betweenness"]
sites = metrics.site

for (idx, (col, label)) in enumerate(
    zip(metric_cols, metric_labels)
)
    row, c = divrem(idx - 1, 2)
    ax = Axis(fig1[row + 1, c + 1];
        xlabel = label,
        yticks = (1:length(sites), sites),
        yreversed = true,
    )
    vals = metrics[!, col]
    colors = [site_color(s) for s in sites]
    barplot!(ax, 1:length(sites), vals;
        color = colors, direction = :x)
    # Add value labels
    for (i, v) in enumerate(vals)
        text!(ax, v, i;
            text = string(round(v, digits=3)),
            fontsize = 14, align = (:left, :center),
            offset = (6, 0))
    end
end

Label(fig1[0, :], "Local Structural Profiles",
    fontsize = 24, font = :bold)

save_fig(fig1, "fig01_structural_profile")

# ===================================================================
# Figure 2: K-core Architecture — normalized to fraction
# ===================================================================

println("Generating Figure 2: K-core architecture...")
kcore = CSV.read(joinpath(RES_DIR, "kcore_composition.csv"), DataFrame)

fig2 = Figure(size = (1000, 600))
ax2 = Axis(fig2[1, 1];
    xlabel = "K-core Shell",
    ylabel = "Fraction of Species",
    title = "K-core Shell Architecture"
)

site_names = unique(kcore.site)
offsets = [-0.25, 0.0, 0.25]
for (i, site) in enumerate(site_names)
    sub = filter(:site => ==(site), kcore)
    total_sp = sum(sub.n_species)
    frac = sub.n_species ./ total_sp
    barplot!(ax2, sub.shell .+ offsets[i], frac;
        width = 0.23,
        color = site_color(site),
        label = site)
    # Annotate max shell
    max_shell = maximum(sub.shell)
    text!(ax2, max_shell + offsets[i],
        maximum(frac) + 0.005;
        text = "k=$max_shell", fontsize = 14,
        align = (:center, :bottom))
end
axislegend(ax2; position = :rt)

save_fig(fig2, "fig02_kcore_architecture")

# ===================================================================
# Figure 3: Robustness Curves — wider, vulnerability gap shaded
# ===================================================================

println("Generating Figure 3: Robustness curves...")
rob = CSV.read(joinpath(RES_DIR, "robustness_curves.csv"), DataFrame)
r50 = CSV.read(joinpath(RES_DIR, "R50_summary.csv"), DataFrame)

fig3 = Figure(size = (1600, 550))
site_names_rob = unique(rob.site)

for (i, site) in enumerate(site_names_rob)
    ax = Axis(fig3[1, i];
        xlabel = "Fraction Removed",
        ylabel = i == 1 ? "Largest Component Fraction" : "",
        title = "($('a' + i - 1)) $site",
        limits = (0, 1, 0, 1)
    )
    hlines!(ax, [0.5]; color = :black, linestyle = :dash,
        linewidth = 0.8)

    sub_site = filter(:site => ==(site), rob)
    strats = unique(sub_site.strategy)

    # Shade vulnerability gap
    if "random" in strats && "betweenness" in strats
        random_df = filter(:strategy => ==("random"), sub_site)
        betw_df = filter(:strategy => ==("betweenness"), sub_site)
        common_x = random_df.fraction_removed
        n_common = min(length(common_x),
            nrow(betw_df))
        band!(ax, common_x[1:n_common],
            betw_df.metric_value[1:n_common],
            random_df.metric_value[1:n_common];
            color = (colorant"#D55E00", 0.12))
    end

    for strat in ["random", "kcore", "degree", "betweenness"]
        strat in strats || continue
        sub = filter(:strategy => ==(strat), sub_site)
        lines!(ax, sub.fraction_removed, sub.metric_value;
            color = strat_color(strat),
            linewidth = 3.0, label = strat)
    end

    # R50 markers
    r50_site = filter(:site => ==(site), r50)
    for row in eachrow(r50_site)
        scatter!(ax, [row.R50], [0.5];
            color = strat_color(row.strategy),
            marker = :diamond, markersize = 14)
    end

    i == 3 && axislegend(ax; position = :lb)
end

save_fig(fig3, "fig03_robustness_curves")

# ===================================================================
# Figure 4: Spectral Trajectory — smoothed + instability shading
# ===================================================================

println("Generating Figure 4: Spectral trajectory...")
spec = CSV.read(joinpath(RES_DIR, "spectral_trajectories.csv"),
    DataFrame)

fig4 = Figure(size = (1000, 650))
ax4 = Axis(fig4[1, 1];
    xlabel = "Removal Step",
    ylabel = "Dominant Eigenvalue (Real Part)",
    title = "Spectral Trajectory — Silent Catastrophe"
)

# Red-shaded instability region
hspan!(ax4, 0.0, 1.0; color = (colorant"#FF0000", 0.08))
hlines!(ax4, [0.0]; color = :red, linestyle = :dash,
    linewidth = 2.0, label = "Stability Boundary")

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

for site in unique(spec.site)
    sub = filter(:site => ==(site), spec)
    c = site_color(site)
    # Raw data as thin lines
    lines!(ax4, sub.step, sub.dominant_eigenvalue_real;
        color = (c, 0.3), linewidth = 1.0)
    # Smoothed trend
    smoothed = rolling_mean(sub.dominant_eigenvalue_real, 5)
    lines!(ax4, sub.step, smoothed;
        color = c, linewidth = 3.0, label = site)

    # Zero-crossing annotation
    cross_idx = findfirst(smoothed .> 0)
    if cross_idx !== nothing && cross_idx > 1
        vlines!(ax4, [sub.step[cross_idx]];
            color = (c, 0.5), linestyle = :dot, linewidth = 1.5)
    end
end
axislegend(ax4; position = :lt)

save_fig(fig4, "fig04_spectral_trajectory")

# ===================================================================
# Figure 5: Caribbean Connectivity Map
# ===================================================================

println("Generating Figure 5: Connectivity map...")
conn = CSV.read(joinpath(RES_DIR, "connectivity_metrics.csv"),
    DataFrame)

fig5 = Figure(size = (1200, 800))
ax5 = Axis(fig5[1, 1];
    xlabel = "Longitude (°W)",
    ylabel = "Latitude (°N)",
    title = "Caribbean Reef Connectivity Network",
    aspect = DataAspect()
)

# Coastline outlines
coast_cuba = [
    (-84.9, 21.9), (-84.0, 21.8), (-82.5, 21.5),
    (-81.0, 22.0), (-80.0, 22.5), (-79.2, 22.4),
    (-77.7, 20.0), (-74.1, 20.3), (-75.1, 21.0),
    (-77.0, 21.5), (-78.0, 22.7), (-79.5, 23.2),
    (-80.5, 23.2), (-81.8, 23.2), (-83.0, 23.0),
    (-84.0, 22.7), (-84.9, 21.9)
]
coast_jamaica = [
    (-78.4, 18.2), (-77.9, 18.5), (-76.2, 18.3),
    (-76.2, 17.7), (-77.0, 17.7), (-78.4, 18.2)
]
coast_cayman = [
    (-81.4, 19.25), (-81.0, 19.25), (-81.0, 19.4),
    (-81.4, 19.4), (-81.4, 19.25)
]

for coast in [coast_cuba, coast_jamaica, coast_cayman]
    poly!(ax5,
        Point2f[(c[1], c[2]) for c in coast];
        color = colorant"#E8E8E8",
        strokecolor = colorant"#888888",
        strokewidth = 1.0)
end

# Connectivity edges
using JLD2
cn_data = load(joinpath(@__DIR__, "..", "data", "processed",
    "connectivity.jld2"), "connectivity")
W = cn_data.weights
coords = cn_data.coordinates
n_units = size(W, 1)

nonzero_w = filter(>(0), vec(W))
if !isempty(nonzero_w)
    w_thresh = quantile(nonzero_w, 0.75)
    for i in 1:n_units, j in 1:n_units
        W[i, j] > w_thresh || continue
        alpha = min(1.0, W[i, j] / maximum(W))
        lines!(ax5,
            [coords[i, 1], coords[j, 1]],
            [coords[i, 2], coords[j, 2]];
            color = (colorant"#4477AA", 0.15 + 0.3 * alpha),
            linewidth = 0.6 + 2.0 * alpha)
    end
end

# Nodes by role
for role_name in ["isolated", "mixed", "stepping_stone",
                  "strong_sink", "strong_source"]
    sub = filter(:role => ==(role_name), conn)
    isempty(sub) && continue
    ms = 8.0 .+ 22.0 .* sub.stepping_stone
    scatter!(ax5, sub.longitude, sub.latitude;
        color = role_color(role_name),
        markersize = ms,
        label = replace(role_name, "_" => " "),
        strokewidth = 0.8, strokecolor = :white)
end

# Island labels — large and bold
text!(ax5, -82.0, 23.7;
    text = "Cuba", fontsize = 20, font = :bold,
    color = colorant"#444444", align = (:center, :bottom))
text!(ax5, -77.5, 17.2;
    text = "Jamaica", fontsize = 18, font = :bold,
    color = colorant"#444444", align = (:center, :top))
text!(ax5, -81.1, 20.0;
    text = "Cayman Is.", fontsize = 16, font = :bold,
    color = colorant"#444444", align = (:center, :bottom))

axislegend(ax5; position = :rb)

save_fig(fig5, "fig05_connectivity_map")

# ===================================================================
# Figure 6: Cross-Scale Synthesis — multi-panel composite
# ===================================================================

println("Generating Figure 6: Cross-scale synthesis...")
synth = CSV.read(joinpath(RES_DIR, "synthesis_table.csv"), DataFrame)

fig6 = Figure(size = (1600, 1000))

# Panel A: Grouped bars of normalized local metrics
ax6a = Axis(fig6[1, 1];
    title = "(a) Local Structural Metrics",
    ylabel = "Normalized Value",
    xticks = (1:nrow(synth),
        [split(row.site, "_")[1] for row in eachrow(synth)])
)

local_cols = [:connectance, :modularity,
              :algebraic_connectivity, :R50_random]
local_labels = ["Connectance", "Modularity", "Alg. Connect.",
                "R\u2085\u2080"]

if all(hasproperty(synth, c) for c in local_cols)
    offsets_6 = [-0.3, -0.1, 0.1, 0.3]
    metric_colors = [colorant"#0072B2", colorant"#D55E00",
                     colorant"#009E73", colorant"#CC79A7"]
    for (j, (col, label)) in enumerate(
        zip(local_cols, local_labels)
    )
        vals = synth[!, col]
        vmin, vmax = extrema(vals)
        norm_vals = vmax > vmin ?
            (vals .- vmin) ./ (vmax - vmin) :
            fill(0.5, length(vals))
        barplot!(ax6a, (1:nrow(synth)) .+ offsets_6[j],
            norm_vals;
            width = 0.18, color = metric_colors[j],
            label = label)
    end
    axislegend(ax6a; position = :rt)
end

# Panel B: Source/Sink/Stepping-stone scores
ax6b = Axis(fig6[1, 2];
    title = "(b) Regional Connectivity Scores",
    ylabel = "Score",
    xticks = (1:nrow(synth),
        [split(row.site, "_")[1] for row in eachrow(synth)])
)

conn_cols = [:source_strength, :sink_dependence, :stepping_stone]
conn_labels = ["Source", "Sink", "Stepping Stone"]
conn_colors = [colorant"#0072B2", colorant"#D55E00",
               colorant"#E69F00"]

if all(hasproperty(synth, c) for c in conn_cols)
    offsets_c = [-0.2, 0.0, 0.2]
    for (j, (col, label)) in enumerate(
        zip(conn_cols, conn_labels)
    )
        barplot!(ax6b,
            (1:nrow(synth)) .+ offsets_c[j],
            synth[!, col];
            width = 0.18, color = conn_colors[j],
            label = label)
    end
    axislegend(ax6b; position = :rt)
end

# Panel C: Quadrant plot
ax6c = Axis(fig6[2, 1];
    title = "(c) Cross-Scale Risk Classification",
    xlabel = "Regional Centrality",
    ylabel = "Local Fragility",
)

vlines!(ax6c, [0.5]; color = :gray60, linestyle = :dash,
    linewidth = 1.5)
hlines!(ax6c, [0.0]; color = :gray60, linestyle = :dash,
    linewidth = 1.5)

cat_colors = Dict(
    "fragile_central" => colorant"#D55E00",
    "fragile_peripheral" => colorant"#E69F00",
    "robust_central" => colorant"#0072B2",
    "robust_peripheral" => colorant"#009E73",
)

for cat in unique(synth.category)
    sub = filter(:category => ==(cat), synth)
    scatter!(ax6c, sub.centrality, sub.fragility;
        color = get(cat_colors, cat, colorant"#999999"),
        markersize = 24,
        label = replace(cat, "_" => " "))
end

for row in eachrow(synth)
    label_text = hasproperty(synth, :site) ?
        "  " * row.site : "  " * row.unit_id
    text!(ax6c, row.centrality, row.fragility;
        text = label_text,
        fontsize = 16, align = (:left, :center))
end
axislegend(ax6c; position = :lt)

# Panel D: Heatmap
ax6d = Axis(fig6[2, 2];
    title = "(d) Multi-Scale Risk Summary",
)

hm_cols = intersect(
    ["fragility", "centrality", "source_strength",
     "sink_dependence", "stepping_stone"],
    names(synth)
)
if !isempty(hm_cols)
    hm_data = Matrix(synth[!, hm_cols])
    for j in 1:size(hm_data, 2)
        col = hm_data[:, j]
        vmin, vmax = extrema(col)
        if vmax > vmin
            hm_data[:, j] = (col .- vmin) ./ (vmax - vmin)
        else
            hm_data[:, j] .= 0.5
        end
    end
    site_labels = hasproperty(synth, :site) ?
        synth.site : synth.unit_id
    heatmap!(ax6d, 1:length(hm_cols), 1:nrow(synth),
        hm_data';
        colormap = Reverse(:RdYlBu))
    ax6d.xticks = (1:length(hm_cols),
        replace.(hm_cols, "_" => " "))
    ax6d.yticks = (1:nrow(synth), site_labels)
    ax6d.xticklabelrotation = π / 5
    # Add cell values
    for xi in 1:length(hm_cols), yi in 1:nrow(synth)
        val = round(hm_data'[xi, yi], digits=2)
        text!(ax6d, xi, yi;
            text = string(val),
            fontsize = 14,
            align = (:center, :center),
            color = val > 0.5 ? :white : :black)
    end
end

save_fig(fig6, "fig06_synthesis_grid")

# ===================================================================
# Figure 7: Food Web Network Diagrams
# ===================================================================

println("Generating Figure 7: Food web diagrams...")

food_webs = load(joinpath(@__DIR__, "..", "data", "processed",
    "food_webs.jld2"), "food_webs")

fig7 = Figure(size = (1700, 650))

for (i, fw) in enumerate(food_webs)
    ax = Axis(fig7[1, i];
        title = "($('a' + i - 1)) $(fw.site_name)\n" *
                "($(nv(fw.graph)) guilds, $(ne(fw.graph)) links)",
        titlesize = 20,
        aspect = DataAspect()
    )
    hidedecorations!(ax; label=false)
    hidespines!(ax)

    n = nv(fw.graph)

    g_undir = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g_undir, s, d)
    end

    core_nums = Graphs.core_number(g_undir)
    max_core = maximum(core_nums)

    node_sizes = [3.5 + 5.5 * log(1 + degree(g_undir, v))
                  for v in 1:n]
    node_colors = [core_nums[v] / max(max_core, 1)
                   for v in 1:n]

    bc = betweenness_centrality(g_undir)
    top5 = sortperm(bc, rev=true)[1:min(5, n)]
    node_stroke = [v in top5 ? colorant"#FF0000" :
        colorant"#FFFFFF00" for v in 1:n]
    node_sw = [v in top5 ? 2.0 : 0.0 for v in 1:n]

    graphplot!(ax, g_undir;
        layout = Stress(),
        node_size = node_sizes,
        node_color = node_colors,
        node_attr = (colormap = :viridis,
                     colorrange = (0, 1)),
        node_strokecolor = node_stroke,
        node_strokewidth = node_sw,
        edge_color = (colorant"#CCCCCC", 0.12),
        edge_width = 0.3)
end

Colorbar(fig7[1, 4]; colormap = :viridis,
    label = "K-core Shell\n(normalized)",
    limits = (0, 1), width = 20)

save_fig(fig7, "fig07_foodweb_diagrams")

# ===================================================================
# Figure 8: Bifurcation Diagram
# ===================================================================

println("Generating Figure 8: Bifurcation diagram...")
bif_file = joinpath(RES_DIR, "bifurcation_sweep.csv")

if isfile(bif_file)
    bif = CSV.read(bif_file, DataFrame)

    fig8 = Figure(size = (1000, 650))
    ax8 = Axis(fig8[1, 1];
        xlabel = "Fishing Pressure Parameter",
        ylabel = "Total Equilibrium Biomass",
        title = "Bifurcation Diagram — Fishing Pressure Sweep"
    )

    for site in unique(bif.site)
        sub = filter(:site => ==(site), bif)
        for sweep_dir in ["forward", "backward"]
            sub_sweep = filter(:sweep => ==(sweep_dir), sub)
            agg = combine(
                groupby(sub_sweep, :parameter),
                :total_biomass => first => :total_biomass,
                :is_stable => first => :is_stable
            )
            sort!(agg, :parameter,
                rev = (sweep_dir == "backward"))

            ls = sweep_dir == "forward" ? :solid : :dash
            label_str = sweep_dir == "forward" ?
                "$site (forward)" : "$site (backward)"
            c = site_color(site)
            lines!(ax8, agg.parameter, agg.total_biomass;
                color = c, linewidth = 2.5,
                linestyle = ls, label = label_str)

            for j in 2:nrow(agg)
                if agg.is_stable[j] != agg.is_stable[j-1]
                    scatter!(ax8,
                        [agg.parameter[j]],
                        [agg.total_biomass[j]];
                        color = :red, marker = :star5,
                        markersize = 18)
                end
            end
        end
    end

    axislegend(ax8; position = :rt)
    save_fig(fig8, "fig08_bifurcation")
else
    println("  Skipped (no bifurcation_sweep.csv)")
end

# ===================================================================
# Figure 9: Cascade Waterfall
# ===================================================================

println("Generating Figure 9: Cascade waterfall...")
casc_file = joinpath(RES_DIR, "cascade_extinctions.csv")

if isfile(casc_file)
    casc = CSV.read(casc_file, DataFrame)
    fig9 = Figure(size = (1400, 550))

    for (i, site) in enumerate(unique(casc.site))
        ax = Axis(fig9[1, i];
            xlabel = "Primary Removal (rank)",
            ylabel = i == 1 ?
                "Secondary Extinctions" : "",
            title = "($('a' + i - 1)) $site"
        )

        for (j, strat) in enumerate(["degree", "betweenness"])
            sub = filter(
                r -> r.site == site && r.strategy == strat,
                casc
            )
            x_offset = j == 1 ? -0.2 : 0.2
            barplot!(ax,
                (1:nrow(sub)) .+ x_offset,
                sub.n_secondary;
                width = 0.35,
                color = strat_color(strat),
                label = strat)
        end

        i == 3 && axislegend(ax; position = :rt)
    end

    save_fig(fig9, "fig09_cascade_waterfall")
else
    println("  Skipped (no cascade_extinctions.csv)")
end

# ===================================================================
# Figure 10: Enhanced Silent Catastrophe (signature figure)
# ===================================================================

println("Generating Figure 10: Silent catastrophe...")
sc_file = joinpath(RES_DIR, "silent_catastrophe_sweep.csv")

if isfile(sc_file)
    sc = CSV.read(sc_file, DataFrame)
    fig10 = Figure(size = (1200, 650))

    for (i, site) in enumerate(unique(sc.site))
        sub = filter(:site => ==(site), sc)

        ax_left = Axis(fig10[1, i];
            xlabel = "Fishing Pressure",
            ylabel = i == 1 ? "Dominant Eigenvalue" : "",
            title = "($('a' + i - 1)) $site",
            yticklabelcolor = colorant"#0072B2"
        )
        ax_right = Axis(fig10[1, i];
            ylabel = i == length(unique(sc.site)) ?
                "EWS Variance" : "",
            yticklabelcolor = colorant"#E69F00",
            yaxisposition = :right,
            xgridvisible = false, ygridvisible = false,
        )
        hidexdecorations!(ax_right)
        hidespines!(ax_right)

        # Instability shading
        hspan!(ax_left, 0.0,
            maximum(sub.dominant_eigenvalue_real) + 0.1;
            color = (colorant"#FF0000", 0.06))
        hlines!(ax_left, [0.0]; color = :red,
            linestyle = :dash, linewidth = 1.5)

        # Eigenvalue
        lines!(ax_left, sub.parameter,
            sub.dominant_eigenvalue_real;
            color = colorant"#0072B2", linewidth = 3.0,
            label = "Eigenvalue")

        # EWS variance
        lines!(ax_right, sub.parameter, sub.ews_variance;
            color = colorant"#E69F00", linewidth = 2.5,
            linestyle = :dash, label = "EWS Variance")

        # Annotate "SILENT ZONE"
        cross_idx = findfirst(
            sub.dominant_eigenvalue_real .> 0
        )
        if cross_idx !== nothing
            vlines!(ax_left, [sub.parameter[cross_idx]];
                color = (colorant"#FF0000", 0.4),
                linewidth = 2.0)
            text!(ax_left,
                sub.parameter[cross_idx] + 0.08,
                minimum(sub.dominant_eigenvalue_real) * 0.5;
                text = "SILENT\nZONE", fontsize = 16,
                color = (colorant"#FF0000", 0.6),
                font = :bold,
                align = (:left, :center))
        end
    end

    save_fig(fig10, "fig10_silent_catastrophe")
else
    println("  Skipped (no silent_catastrophe_sweep.csv)")
end

# ===================================================================
# Figure 11: Reactivity + Sensitivity Envelopes
# ===================================================================

println("Generating Figure 11: Reactivity & sensitivity...")

react_file = joinpath(RES_DIR, "reactivity_trajectories.csv")
sens_file = joinpath(RES_DIR, "spectral_sensitivity.csv")

fig11 = Figure(size = (1500, 650))

# Panel A: Reactivity vs Stability
if isfile(react_file)
    react = CSV.read(react_file, DataFrame)

    ax11a = Axis(fig11[1, 1];
        xlabel = "Dominant Eigenvalue (stability)",
        ylabel = "Reactivity",
        title = "(a) Stability vs Reactivity"
    )

    vlines!(ax11a, [0.0]; color = :red, linestyle = :dash,
        linewidth = 1.5)
    hlines!(ax11a, [0.0]; color = :blue, linestyle = :dash,
        linewidth = 1.5)

    xlims_r = extrema(react.dominant_eigenvalue_real)
    poly!(ax11a,
        Point2f[
            (min(xlims_r[1], -0.5), 0),
            (0, 0),
            (0, maximum(react.reactivity) + 0.1),
            (min(xlims_r[1], -0.5),
             maximum(react.reactivity) + 0.1)
        ];
        color = (colorant"#E69F00", 0.12))
    text!(ax11a,
        xlims_r[1] * 0.7,
        maximum(react.reactivity) * 0.8;
        text = "Stable but\nReactive",
        fontsize = 16,
        color = (colorant"#E69F00", 0.6),
        font = :bold,
        align = (:center, :center))

    for site in unique(react.site)
        sub = filter(:site => ==(site), react)
        scatter!(ax11a, sub.dominant_eigenvalue_real,
            sub.reactivity;
            color = site_color(site), markersize = 10,
            label = site)
    end
    axislegend(ax11a; position = :rb)
end

# Panel B: Spectral trajectory with Monte Carlo CI
if isfile(sens_file)
    sens = CSV.read(sens_file, DataFrame)

    ax11b = Axis(fig11[1, 2];
        xlabel = "Removal Step",
        ylabel = "Dominant Eigenvalue",
        title = "(b) Spectral Trajectory with 90% CI"
    )

    hlines!(ax11b, [0.0]; color = :red, linestyle = :dash,
        linewidth = 1.5)

    for site in unique(sens.site)
        sub = filter(:site => ==(site), sens)
        c = site_color(site)
        band!(ax11b, sub.step,
            sub.eigenvalue_q05, sub.eigenvalue_q95;
            color = (c, 0.2))
        lines!(ax11b, sub.step, sub.eigenvalue_mean;
            color = c, linewidth = 2.5, label = site)
    end
    axislegend(ax11b; position = :lt)
end

save_fig(fig11, "fig11_reactivity_sensitivity")

println("\nAll 11 figures generated successfully.")
println("Output directory: $FIG_DIR")
