# 08_make_figures.jl -- Generate all 11 publication-quality figures
#
# Produces: figures/fig{01-11}_{name}.{png,pdf}

using EcoRiskNetworks
using CairoMakie
using CSV
using DataFrames
using Statistics
using Graphs
using GraphMakie
using NetworkLayout
using LinearAlgebra
using JLD2

const RES_DIR = joinpath(@__DIR__, "..", "results")
const FIG_DIR = joinpath(@__DIR__, "..", "figures")
mkpath(FIG_DIR)

# --- Publication theme ---
pub_theme = Theme(
    fontsize = 18,
    Axis = (
        xlabelsize = 20, ylabelsize = 20, titlesize = 22,
        xticklabelsize = 16, yticklabelsize = 16,
        xgridvisible = false, ygridvisible = false,
        spinewidth = 1.5, xtickwidth = 1.2, ytickwidth = 1.2,
        xticksize = 6, yticksize = 6,
    ),
    Legend = (
        labelsize = 16, titlesize = 18,
        framevisible = true, padding = (8, 8, 6, 6),
    ),
    Colorbar = (labelsize = 18, ticklabelsize = 14),
)
set_theme!(pub_theme)

# --- Colors (Okabe-Ito colorblind-safe) ---
const RIVER_COLORS = Dict(
    "Glatt"  => colorant"#E69F00",
    "Necker" => colorant"#56B4E9",
    "Thur"   => colorant"#009E73",
)
const ROLE_COLORS = Dict(
    "strong_source"  => colorant"#0072B2",
    "strong_sink"    => colorant"#D55E00",
    "stepping_stone" => colorant"#E69F00",
    "mixed"          => colorant"#CC79A7",
    "isolated"       => colorant"#999999",
)
const STRATEGY_COLORS = Dict(
    "random"      => colorant"#999999",
    "kcore"       => colorant"#009E73",
    "degree"      => colorant"#0072B2",
    "betweenness" => colorant"#D55E00",
)

function get_river(site_name)
    parts = split(site_name, "_")
    return length(parts) >= 1 ? parts[1] : site_name
end

river_color(s) = get(RIVER_COLORS, get_river(s), colorant"#000000")
role_color(r) = get(ROLE_COLORS, r, colorant"#999999")
strat_color(s) = get(STRATEGY_COLORS, s, colorant"#000000")

function save_fig(fig, name)
    save(joinpath(FIG_DIR, "$(name).png"), fig, px_per_unit=4)
    save(joinpath(FIG_DIR, "$(name).pdf"), fig)
    println("  Saved $(name).{png,pdf}")
end

# ===================================================================
# Figure 1: Structural Profiles -- boxplots by river (N~69 sites)
# ===================================================================

println("Generating Figure 1: Structural profiles...")
metrics = CSV.read(joinpath(RES_DIR, "local_metrics.csv"), DataFrame)
metrics.river = get_river.(metrics.site)

fig1 = Figure(size = (1200, 800))
metric_cols = ["connectance", "modularity",
               "algebraic_connectivity", "max_kcore"]
metric_labels = ["Connectance", "Modularity",
                 "Algebraic Connectivity", "Max K-core"]

rivers_sorted = ["Thur", "Necker", "Glatt"]

for (idx, (col, label)) in enumerate(
    zip(metric_cols, metric_labels))
    row, c = divrem(idx - 1, 2)
    ax = Axis(fig1[row + 1, c + 1]; ylabel = label)

    for (i, river) in enumerate(rivers_sorted)
        sub = filter(:river => ==(river), metrics)
        isempty(sub) && continue
        vals = sub[!, col]
        boxplot!(ax, fill(i, length(vals)), vals;
            color = RIVER_COLORS[river], width = 0.6,
            label = river)
    end
    ax.xticks = (1:3, rivers_sorted)
end

Label(fig1[0, :], "Local Structural Profiles by River",
    fontsize = 24, font = :bold)
save_fig(fig1, "fig01_structural_profile")

# ===================================================================
# Figure 2: K-core Architecture -- one representative per river
# ===================================================================

println("Generating Figure 2: K-core architecture...")
kcore = CSV.read(
    joinpath(RES_DIR, "kcore_composition.csv"), DataFrame)
kcore.river = get_river.(kcore.site)

fig2 = Figure(size = (1200, 500))

for (i, river) in enumerate(rivers_sorted)
    river_sites = unique(
        filter(:river => ==(river), kcore).site)
    isempty(river_sites) && continue
    rep_site = first(sort(river_sites))
    sub = filter(:site => ==(rep_site), kcore)

    ax = Axis(fig2[1, i];
        xlabel = "K-core Shell",
        ylabel = i == 1 ? "Fraction of Species" : "",
        title = "$river ($rep_site)"
    )
    barplot!(ax, sub.shell, sub.fraction;
        color = RIVER_COLORS[river])
end
save_fig(fig2, "fig02_kcore_architecture")

# ===================================================================
# Figure 3: Robustness -- R50 violins + representative curves
# ===================================================================

println("Generating Figure 3: Robustness...")
rob = CSV.read(
    joinpath(RES_DIR, "robustness_curves.csv"), DataFrame)
r50 = CSV.read(joinpath(RES_DIR, "R50_summary.csv"), DataFrame)
r50.river = get_river.(r50.site)

fig3 = Figure(size = (1600, 600))

# Panel A: R50 violins by river for random strategy
ax3a = Axis(fig3[1, 1];
    ylabel = "R\u2085\u2080 (Random)",
    title = "(a) Robustness Distribution"
)
r50_random = filter(:strategy => ==("random"), r50)
for (i, river) in enumerate(rivers_sorted)
    sub = filter(:river => ==(river), r50_random)
    isempty(sub) && continue
    violin!(ax3a, fill(i, nrow(sub)), sub.R50;
        color = (RIVER_COLORS[river], 0.6))
    scatter!(ax3a, fill(i, nrow(sub)), sub.R50;
        color = RIVER_COLORS[river], markersize = 6)
end
ax3a.xticks = (1:3, rivers_sorted)

# Panels B-D: Representative robustness curves (one per river)
for (panel_idx, river) in enumerate(rivers_sorted)
    river_sites = unique(filter(
        r -> get_river(r.site) == river, rob).site)
    isempty(river_sites) && continue
    rep_site = first(sort(river_sites))

    ax = Axis(fig3[1, panel_idx + 1];
        xlabel = "Fraction Removed",
        ylabel = panel_idx == 1 ? "Largest Component" : "",
        title = "($('a' + panel_idx)) $rep_site",
        limits = (0, 1, 0, 1)
    )
    hlines!(ax, [0.5]; color = :black, linestyle = :dash,
        linewidth = 0.8)

    sub_site = filter(:site => ==(rep_site), rob)

    # Shade vulnerability gap between random and betweenness
    strats = unique(sub_site.strategy)
    if "random" in strats && "betweenness" in strats
        random_df = filter(:strategy => ==("random"), sub_site)
        betw_df = filter(
            :strategy => ==("betweenness"), sub_site)
        n_common = min(nrow(random_df), nrow(betw_df))
        band!(ax,
            random_df.fraction_removed[1:n_common],
            betw_df.metric_value[1:n_common],
            random_df.metric_value[1:n_common];
            color = (colorant"#D55E00", 0.12))
    end

    for strat in ["random", "kcore", "degree", "betweenness"]
        sub = filter(:strategy => ==(strat), sub_site)
        isempty(sub) && continue
        lines!(ax, sub.fraction_removed, sub.metric_value;
            color = strat_color(strat), linewidth = 2.5,
            label = strat)
    end

    # R50 markers
    r50_site = filter(:site => ==(rep_site), r50)
    for row in eachrow(r50_site)
        scatter!(ax, [row.R50], [0.5];
            color = strat_color(row.strategy),
            marker = :diamond, markersize = 14)
    end

    panel_idx == 3 && axislegend(ax; position = :lb)
end
save_fig(fig3, "fig03_robustness_curves")

# ===================================================================
# Figure 4: Spectral Trajectory -- smoothed + instability shading
# ===================================================================

println("Generating Figure 4: Spectral trajectory...")
spec = CSV.read(joinpath(RES_DIR, "spectral_trajectories.csv"),
    DataFrame)

fig4 = Figure(size = (1000, 650))
ax4 = Axis(fig4[1, 1];
    xlabel = "Removal Step",
    ylabel = "Dominant Eigenvalue (Real Part)",
    title = "Spectral Trajectory -- Silent Catastrophe"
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

# Show one representative per river
for river in rivers_sorted
    sites = unique(filter(
        r -> get_river(r.site) == river, spec).site)
    isempty(sites) && continue
    site = first(sort(sites))
    sub = filter(:site => ==(site), spec)
    c = RIVER_COLORS[river]

    # Raw data as thin lines
    lines!(ax4, sub.step, sub.dominant_eigenvalue_real;
        color = (c, 0.3), linewidth = 1.0)
    # Smoothed trend
    smoothed = rolling_mean(sub.dominant_eigenvalue_real, 5)
    lines!(ax4, sub.step, smoothed;
        color = c, linewidth = 3.0,
        label = "$river ($site)")

    # Zero-crossing annotation
    cross_idx = findfirst(smoothed .> 0)
    if cross_idx !== nothing && cross_idx > 1
        vlines!(ax4, [sub.step[cross_idx]];
            color = (c, 0.5), linestyle = :dot,
            linewidth = 1.5)
    end
end
axislegend(ax4; position = :lt)
save_fig(fig4, "fig04_spectral_trajectory")

# ===================================================================
# Figure 5: Swiss River Network Map -- dendritic river lines
# ===================================================================

println("Generating Figure 5: River network map...")
conn = CSV.read(joinpath(RES_DIR, "connectivity_metrics.csv"),
    DataFrame)

fig5 = Figure(size = (1400, 900))
ax5 = Axis(fig5[1, 1];
    xlabel = "Longitude (deg E)",
    ylabel = "Latitude (deg N)",
    title = "Swiss River Network Connectivity",
    aspect = DataAspect(),
    backgroundcolor = colorant"#F5F0E1",  # land cream
)

# Load connectivity for edges
cn_data = load(joinpath(@__DIR__, "..", "data", "processed",
    "connectivity.jld2"), "connectivity")
W = cn_data.weights
coords = cn_data.coordinates
n_units = size(W, 1)

# Draw river channels as thick lines between sequential sites
conn.river = [get_river(id) for id in conn.unit_id]

for river in ["Thur", "Necker", "Glatt"]
    sub = filter(:river => ==(river), conn)
    isempty(sub) && continue
    # Sort by longitude for river flow direction
    sort!(sub, :longitude, rev=true)
    if nrow(sub) > 1
        lines!(ax5, sub.longitude, sub.latitude;
            color = (colorant"#2C5F8A", 0.3),
            linewidth = 4.0)
    end
end

# Draw connectivity edges (top quartile by weight)
nonzero_w = filter(>(0), vec(W))
if !isempty(nonzero_w)
    w_thresh = quantile(nonzero_w, 0.75)
    w_max = maximum(W)
    for i in 1:n_units, j in 1:n_units
        W[i, j] > w_thresh || continue
        alpha = min(1.0, W[i, j] / w_max)
        x1, y1 = coords[i, 1], coords[i, 2]
        x2, y2 = coords[j, 1], coords[j, 2]
        lines!(ax5, [x1, x2], [y1, y2];
            color = (colorant"#2C5F8A",
                     0.08 + 0.25 * alpha),
            linewidth = 0.5 + 2.0 * alpha)
    end
end

# Nodes by role (draw isolated first, active roles on top)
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

# River labels
text!(ax5, 9.0, 47.58;
    text = "Thur", fontsize = 24, font = :bold,
    color = colorant"#009E73", align = (:center, :bottom))
text!(ax5, 9.15, 47.35;
    text = "Necker", fontsize = 20, font = :bold,
    color = colorant"#56B4E9", align = (:center, :top))
text!(ax5, 8.65, 47.35;
    text = "Glatt", fontsize = 20, font = :bold,
    color = colorant"#E69F00", align = (:center, :top))

axislegend(ax5; position = :rb, labelsize = 14,
    framevisible = true, backgroundcolor = (:white, 0.85))
save_fig(fig5, "fig05_connectivity_map")

# ===================================================================
# Figure 6: Cross-Scale Synthesis -- 4-panel composite (~69 sites)
# ===================================================================

println("Generating Figure 6: Cross-scale synthesis...")
synth = CSV.read(
    joinpath(RES_DIR, "synthesis_table.csv"), DataFrame)
synth.river = get_river.(synth.site)

fig6 = Figure(size = (1600, 1000))

# Panel A: Local metrics boxplots by river
ax6a = Axis(fig6[1, 1];
    title = "(a) Local Fragility Components",
    ylabel = "Normalized Value"
)
local_cols = [:connectance, :modularity,
              :algebraic_connectivity, :R50_random]
local_labels = ["C", "M", "AC", "R\u2085\u2080"]

if all(hasproperty(synth, c) for c in local_cols)
    positions = Float64[]
    values = Float64[]
    colors = []
    for (mi, col) in enumerate(local_cols)
        vals = synth[!, col]
        vmin, vmax = extrema(vals)
        for (ri, river) in enumerate(rivers_sorted)
            sub = filter(:river => ==(river), synth)
            isempty(sub) && continue
            sub_norm = vmax > vmin ?
                (sub[!, col] .- vmin) ./ (vmax - vmin) :
                fill(0.5, nrow(sub))
            pos = mi + (ri - 2) * 0.25
            append!(positions,
                fill(pos, length(sub_norm)))
            append!(values, sub_norm)
            append!(colors,
                fill(RIVER_COLORS[river], length(sub_norm)))
        end
    end
    boxplot!(ax6a, positions, values;
        color = colors, width = 0.22)
    ax6a.xticks = (1:4, local_labels)
end

# Panel B: Connectivity scores by river
ax6b = Axis(fig6[1, 2];
    title = "(b) Regional Connectivity Scores",
    ylabel = "Score"
)
conn_cols = [:source_strength, :sink_dependence,
             :stepping_stone]
conn_labels = ["Source", "Sink", "Step. Stone"]

if all(hasproperty(synth, c) for c in conn_cols)
    for (mi, (col, label)) in enumerate(
        zip(conn_cols, conn_labels))
        for (ri, river) in enumerate(rivers_sorted)
            sub = filter(:river => ==(river), synth)
            isempty(sub) && continue
            pos = mi + (ri - 2) * 0.25
            boxplot!(ax6b, fill(pos, nrow(sub)),
                sub[!, col];
                color = RIVER_COLORS[river], width = 0.22)
        end
    end
    ax6b.xticks = (1:3, conn_labels)
end

# Panel C: Quadrant plot (THE SHOWCASE -- ~69 points)
ax6c = Axis(fig6[2, 1:2];
    title = "(c) Cross-Scale Risk Classification " *
            "($(nrow(synth)) sites)",
    xlabel = "Regional Centrality",
    ylabel = "Local Fragility (z-scored)",
)

vlines!(ax6c, [0.5]; color = :gray60, linestyle = :dash,
    linewidth = 1.5)
hlines!(ax6c, [0.0]; color = :gray60, linestyle = :dash,
    linewidth = 1.5)

cat_colors = Dict(
    "fragile_central"    => colorant"#D55E00",
    "fragile_peripheral" => colorant"#E69F00",
    "robust_central"     => colorant"#0072B2",
    "robust_peripheral"  => colorant"#009E73",
)

for cat in unique(synth.category)
    sub = filter(:category => ==(cat), synth)
    colors = [RIVER_COLORS[get_river(s)] for s in sub.site]
    scatter!(ax6c, sub.centrality, sub.fragility;
        color = colors,
        markersize = 16,
        marker = cat in [
            "fragile_central", "fragile_peripheral"
        ] ? :utriangle : :circle,
        strokecolor = get(cat_colors, cat,
            colorant"#999999"),
        strokewidth = 2.0,
        label = replace(cat, "_" => " "))
end
axislegend(ax6c; position = :lt)

save_fig(fig6, "fig06_synthesis_grid")

# ===================================================================
# Figure 7: Food Web Adjacency Heatmaps (3 representative)
# ===================================================================

println("Generating Figure 7: Food web adjacency...")
food_webs = load(joinpath(@__DIR__, "..", "data", "processed",
    "food_webs.jld2"), "food_webs")

# Pick one representative per river (largest by species count)
rep_fws = []
for river in rivers_sorted
    river_fws = filter(
        fw -> get_river(fw.site_name) == river, food_webs)
    isempty(river_fws) && continue
    push!(rep_fws,
        sort(river_fws, by=nspecies, rev=true)[1])
end

fig7 = Figure(size = (2000, 700))
for (i, fw) in enumerate(rep_fws)
    n = nv(fw.graph)

    # Build undirected graph (no self-loops) for k-core
    g_undir = SimpleGraph(n)
    for e in edges(fw.graph)
        s, d = src(e), dst(e)
        s != d && add_edge!(g_undir, s, d)
    end

    core_nums = Graphs.core_number(g_undir)
    max_core = maximum(core_nums)

    # Sort species by k-core shell, then by degree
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

    river = get_river(fw.site_name)
    ax = Axis(fig7[1, i];
        title = "($('a' + i - 1)) $(fw.site_name)\n" *
                "($(nv(fw.graph)) taxa, " *
                "$(ne(fw.graph)) links)",
        titlesize = 20,
        xlabel = "Species (sorted by k-core)",
        ylabel = i == 1 ?
            "Species (sorted by k-core)" : "",
        aspect = 1, yreversed = true,
    )

    heatmap!(ax, 1:n, 1:n, adj_sorted;
        colormap = [:white, colorant"#0D1B3E"],
        colorrange = (0, 1))

    # Annotate k-core shell boundaries
    sorted_cores = core_nums[order]
    prev = sorted_cores[1]
    for j in 2:n
        if sorted_cores[j] != prev
            hlines!(ax, [j - 0.5];
                color = (colorant"#FF6600", 0.6),
                linewidth = 1.0)
            vlines!(ax, [j - 0.5];
                color = (colorant"#FF6600", 0.6),
                linewidth = 1.0)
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
    colormap = [:white, colorant"#0D1B3E"],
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
        xlabel = "Nutrient Loading Parameter",
        ylabel = "Total Equilibrium Biomass",
        title = "Bifurcation Diagram -- Eutrophication Sweep"
    )

    for site in unique(bif.site)
        sub = filter(:site => ==(site), bif)
        c = river_color(site)
        river = get_river(site)
        for sweep_dir in ["forward", "backward"]
            sub_sweep = filter(
                :sweep => ==(sweep_dir), sub)
            agg = combine(
                groupby(sub_sweep, :parameter),
                :total_biomass => first => :total_biomass,
                :is_stable => first => :is_stable
            )
            sort!(agg, :parameter,
                rev = (sweep_dir == "backward"))

            ls = sweep_dir == "forward" ? :solid : :dash
            label_str = sweep_dir == "forward" ?
                "$river ($site)" : nothing
            lines!(ax8, agg.parameter, agg.total_biomass;
                color = c, linewidth = 2.5,
                linestyle = ls, label = label_str)

            # Mark stability transitions
            for j in 2:nrow(agg)
                if agg.is_stable[j] != agg.is_stable[j-1]
                    scatter!(ax8, [agg.parameter[j]],
                        [agg.total_biomass[j]];
                        color = :red, marker = :star5,
                        markersize = 18)
                end
            end
        end
    end

    axislegend(ax8; position = :rt, labelsize = 12)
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
    sites = unique(casc.site)
    n_sites = length(sites)
    fig9 = Figure(size = (500 * n_sites, 550))

    for (i, site) in enumerate(sites)
        ax = Axis(fig9[1, i];
            xlabel = "Primary Removal (rank)",
            ylabel = i == 1 ?
                "Secondary Extinctions" : "",
            title = "($('a' + i - 1)) $(get_river(site))"
        )

        for (j, strat) in enumerate(
            ["degree", "betweenness"])
            sub = filter(
                r -> r.site == site && r.strategy == strat,
                casc)
            x_offset = j == 1 ? -0.2 : 0.2
            barplot!(ax,
                (1:nrow(sub)) .+ x_offset,
                sub.n_secondary;
                width = 0.35,
                color = strat_color(strat),
                label = strat)
        end

        i == n_sites && axislegend(ax; position = :rt)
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
    sites = unique(sc.site)
    n_sites = length(sites)
    fig10 = Figure(size = (500 * n_sites, 700))

    for (i, site) in enumerate(sites)
        sub = filter(:site => ==(site), sc)

        ax_left = Axis(fig10[1, i];
            xlabel = "Nutrient Loading",
            ylabel = i == 1 ? "Dominant Eigenvalue" : "",
            title = "($('a' + i - 1)) $(get_river(site))",
            titlesize = 18,
            xlabelsize = 16, ylabelsize = 16,
            yticklabelcolor = colorant"#0072B2"
        )
        ax_right = Axis(fig10[1, i];
            ylabel = i == n_sites ?
                "EWS Variance" : "",
            ylabelsize = 16,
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

        # Eigenvalue trajectory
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
            sub.dominant_eigenvalue_real .> 0)
        if cross_idx !== nothing
            vlines!(ax_left, [sub.parameter[cross_idx]];
                color = (colorant"#FF0000", 0.4),
                linewidth = 2.0)
            text!(ax_left,
                sub.parameter[cross_idx] + 0.08,
                minimum(
                    sub.dominant_eigenvalue_real) * 0.5;
                text = "SILENT\nZONE", fontsize = 18,
                color = (colorant"#FF0000", 0.6),
                font = :bold, align = (:left, :center))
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
        font = :bold, align = (:center, :center))

    for site in unique(react.site)
        sub = filter(:site => ==(site), react)
        scatter!(ax11a, sub.dominant_eigenvalue_real,
            sub.reactivity;
            color = river_color(site), markersize = 10,
            label = "$(get_river(site)) ($site)")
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
        c = river_color(site)
        band!(ax11b, sub.step,
            sub.eigenvalue_q05, sub.eigenvalue_q95;
            color = (c, 0.2))
        lines!(ax11b, sub.step, sub.eigenvalue_mean;
            color = c, linewidth = 2.5,
            label = "$(get_river(site)) ($site)")
    end
    axislegend(ax11b; position = :lt)
end

save_fig(fig11, "fig11_reactivity_sensitivity")

println("\nAll 11 figures generated successfully.")
println("Output directory: $FIG_DIR")
