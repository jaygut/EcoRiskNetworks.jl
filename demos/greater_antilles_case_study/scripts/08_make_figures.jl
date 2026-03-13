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

fig5 = Figure(size = (1400, 900))
ax5 = Axis(fig5[1, 1];
    xlabel = "Longitude (°W)",
    ylabel = "Latitude (°N)",
    title = "Greater Antilles Reef Connectivity Network",
    aspect = DataAspect(),
    backgroundcolor = colorant"#D6EAF8",  # ocean blue
)

# --- Detailed coastline polygons ---
# Cuba (detailed, ~60 points around the island)
coast_cuba_north = [
    (-84.95, 21.85), (-84.50, 21.80), (-84.00, 22.00),
    (-83.55, 22.20), (-83.15, 22.40), (-82.70, 23.00),
    (-82.30, 23.10), (-81.85, 23.15), (-81.40, 23.20),
    (-81.00, 23.15), (-80.60, 23.05), (-80.30, 22.95),
    (-80.05, 22.80), (-79.80, 22.70), (-79.55, 22.80),
    (-79.20, 22.70), (-78.85, 22.55), (-78.50, 22.45),
    (-78.10, 22.30), (-77.70, 22.15), (-77.10, 21.70),
    (-76.85, 21.50), (-76.60, 21.25), (-76.20, 20.85),
    (-75.80, 20.35), (-75.60, 20.10), (-75.10, 19.85),
    (-74.15, 20.10), (-74.30, 20.30),
]
coast_cuba_south = [
    (-74.30, 20.30), (-74.60, 20.60), (-75.30, 20.80),
    (-76.00, 21.00), (-76.50, 21.20), (-77.00, 21.50),
    (-77.60, 21.75), (-78.00, 21.90), (-78.40, 22.10),
    (-78.80, 22.00), (-79.10, 21.80), (-79.60, 21.60),
    (-79.90, 21.40), (-80.30, 21.55), (-80.80, 21.80),
    (-81.20, 21.90), (-81.60, 21.80), (-82.10, 21.50),
    (-82.50, 21.40), (-83.00, 21.60), (-83.40, 21.80),
    (-83.80, 21.80), (-84.20, 21.75), (-84.50, 21.70),
    (-84.75, 21.75), (-84.95, 21.85),
]
coast_cuba = vcat(coast_cuba_north, coast_cuba_south)

# Jamaica (detailed)
coast_jamaica = [
    (-78.37, 18.23), (-78.20, 18.40), (-77.95, 18.47),
    (-77.70, 18.50), (-77.40, 18.45), (-77.10, 18.40),
    (-76.80, 18.38), (-76.50, 18.30), (-76.25, 18.25),
    (-76.18, 18.15), (-76.20, 17.97), (-76.30, 17.85),
    (-76.50, 17.77), (-76.80, 17.73), (-77.10, 17.72),
    (-77.40, 17.73), (-77.70, 17.78), (-78.00, 17.85),
    (-78.20, 18.00), (-78.35, 18.15), (-78.37, 18.23),
]

# Grand Cayman
coast_grand_cayman = [
    (-81.42, 19.26), (-81.35, 19.35), (-81.20, 19.38),
    (-81.05, 19.37), (-80.92, 19.32), (-80.90, 19.28),
    (-80.95, 19.25), (-81.10, 19.23), (-81.25, 19.24),
    (-81.42, 19.26),
]

# Little Cayman + Cayman Brac (simplified as one)
coast_cayman_brac = [
    (-80.12, 19.68), (-80.05, 19.72), (-79.80, 19.73),
    (-79.72, 19.71), (-79.72, 19.68), (-79.85, 19.66),
    (-80.05, 19.66), (-80.12, 19.68),
]

# Hispaniola (partial west coast, for geographic context)
coast_hispaniola = [
    (-74.45, 18.10), (-74.10, 18.50), (-73.60, 18.60),
    (-73.40, 18.50), (-72.80, 18.50), (-72.30, 18.60),
    (-71.80, 18.70), (-71.65, 19.15), (-71.70, 19.60),
    (-72.00, 19.80), (-72.30, 19.90), (-72.80, 19.80),
    (-73.10, 19.95), (-73.40, 19.90), (-73.60, 19.95),
    (-73.85, 19.70), (-74.10, 19.75), (-74.45, 19.60),
    (-74.70, 19.45), (-74.50, 18.90), (-74.30, 18.60),
    (-74.15, 18.30), (-74.45, 18.10),
]

# Bahamas (Andros + Great Inagua for context)
coast_andros = [
    (-78.50, 24.00), (-78.10, 24.60), (-77.80, 25.00),
    (-77.55, 24.80), (-77.50, 24.40), (-77.60, 24.10),
    (-77.80, 23.80), (-78.10, 23.75), (-78.50, 24.00),
]
coast_inagua = [
    (-73.70, 20.95), (-73.40, 21.15), (-73.00, 21.10),
    (-73.00, 20.90), (-73.30, 20.75), (-73.70, 20.95),
]

# Draw all land masses
land_color = colorant"#F5F0E1"  # warm cream for land
shore_color = colorant"#8B7D6B"
for coast in [coast_cuba, coast_jamaica, coast_grand_cayman,
              coast_cayman_brac, coast_hispaniola,
              coast_andros, coast_inagua]
    poly!(ax5,
        Point2f[(c[1], c[2]) for c in coast];
        color = land_color,
        strokecolor = shore_color,
        strokewidth = 1.2)
end

# --- Connectivity edges ---
using JLD2
cn_data = load(joinpath(@__DIR__, "..", "data", "processed",
    "connectivity.jld2"), "connectivity")
W = cn_data.weights
coords = cn_data.coordinates
n_units = size(W, 1)

nonzero_w = filter(>(0), vec(W))
if !isempty(nonzero_w)
    w_thresh = quantile(nonzero_w, 0.75)
    w_max = maximum(W)
    for i in 1:n_units, j in 1:n_units
        W[i, j] > w_thresh || continue
        alpha = min(1.0, W[i, j] / w_max)
        # Draw curved arcs for visual appeal
        x1, y1 = coords[i, 1], coords[i, 2]
        x2, y2 = coords[j, 1], coords[j, 2]
        # Simple bezier midpoint offset
        mx = (x1 + x2) / 2 + 0.15 * (y2 - y1)
        my = (y1 + y2) / 2 - 0.15 * (x2 - x1)
        ts = range(0, 1, length=20)
        xs = @. (1-ts)^2 * x1 + 2*(1-ts)*ts * mx + ts^2 * x2
        ys = @. (1-ts)^2 * y1 + 2*(1-ts)*ts * my + ts^2 * y2
        lines!(ax5, xs, ys;
            color = (colorant"#2C5F8A", 0.12 + 0.35 * alpha),
            linewidth = 0.5 + 2.5 * alpha)
    end
end

# --- Nodes by role (draw isolated first, then active roles on top) ---
for role_name in ["isolated", "mixed", "stepping_stone",
                  "strong_sink", "strong_source"]
    sub = filter(:role => ==(role_name), conn)
    isempty(sub) && continue
    ms = 8.0 .+ 22.0 .* sub.stepping_stone
    scatter!(ax5, sub.longitude, sub.latitude;
        color = role_color(role_name),
        markersize = ms,
        label = replace(role_name, "_" => " "),
        strokewidth = 1.2, strokecolor = :white)
end

# --- Island labels ---
text!(ax5, -80.0, 24.0;
    text = "Cuba", fontsize = 22, font = :bold,
    color = colorant"#3C3C3C", align = (:center, :bottom))
text!(ax5, -77.2, 17.2;
    text = "Jamaica", fontsize = 18, font = :bold,
    color = colorant"#3C3C3C", align = (:center, :top))
text!(ax5, -81.6, 19.0;
    text = "Cayman\nIslands", fontsize = 14, font = :bold,
    color = colorant"#3C3C3C", align = (:right, :center))
text!(ax5, -73.0, 20.2;
    text = "Hispaniola", fontsize = 14,
    color = colorant"#777777", align = (:center, :center))

axislegend(ax5; position = :rb, labelsize = 14,
    framevisible = true, backgroundcolor = (:white, 0.85))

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

println("Generating Figure 7: Food web adjacency structure...")

food_webs = load(joinpath(@__DIR__, "..", "data", "processed",
    "food_webs.jld2"), "food_webs")

fig7 = Figure(size = (1800, 600))

for (i, fw) in enumerate(food_webs)
    n = nv(fw.graph)

    # Build undirected graph (no self-loops) for k-core
    g_undir = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g_undir, s, d)
    end

    core_nums = Graphs.core_number(g_undir)
    max_core = maximum(core_nums)

    # Sort species by k-core shell, then by degree within shell
    deg = [degree(g_undir, v) for v in 1:n]
    order = sortperm(collect(zip(core_nums, deg)))

    # Build adjacency matrix in sorted order
    adj = zeros(Float64, n, n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        if s != d
            adj[s, d] = 1.0
            adj[d, s] = 1.0
        end
    end
    adj_sorted = adj[order, order]

    # Plot as heatmap
    ax = Axis(fig7[1, i];
        title = "($('a' + i - 1)) $(fw.site_name)\n" *
                "($(nv(fw.graph)) guilds, $(ne(fw.graph)) links)",
        titlesize = 20,
        xlabel = "Species (sorted by k-core)",
        ylabel = "Species (sorted by k-core)",
        aspect = 1,
        yreversed = true,
    )

    heatmap!(ax, 1:n, 1:n, adj_sorted;
        colormap = [:white, colorant"#1B2A4A"],
        colorrange = (0, 1))

    # Annotate k-core shell boundaries
    sorted_cores = core_nums[order]
    prev = sorted_cores[1]
    for j in 2:n
        if sorted_cores[j] != prev
            # Draw boundary line
            hlines!(ax, [j - 0.5]; color = (colorant"#E69F00", 0.4),
                linewidth = 0.5)
            vlines!(ax, [j - 0.5]; color = (colorant"#E69F00", 0.4),
                linewidth = 0.5)
            prev = sorted_cores[j]
        end
    end

    # Label the inner core block
    core_start = findfirst(==(max_core), sorted_cores)
    if core_start !== nothing
        n_core = count(==(max_core), sorted_cores)
        text!(ax, core_start + n_core / 2, 10.0;
            text = "k=$(max_core)\ncore",
            fontsize = 12, color = colorant"#E69F00",
            align = (:center, :top))
    end
end

# Shared colorbar
Colorbar(fig7[1, 4];
    colormap = [:white, colorant"#1B2A4A"],
    label = "Trophic\nInteraction",
    limits = (0, 1), width = 20,
    ticks = ([0, 1], ["absent", "present"]))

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
