# 08_make_figures.jl — Generate all 6 publication-quality figures
#
# Produces: figures/fig{1-6}_{name}.{png,pdf}

using CairoMakie
using CSV
using DataFrames
using Statistics

const RES_DIR = joinpath(@__DIR__, "..", "results")
const FIG_DIR = joinpath(@__DIR__, "..", "figures")

mkpath(FIG_DIR)

# Set publication theme
set_theme!(theme_minimal())
update_theme!(
    fontsize = 14,
    Axis = (
        xlabelsize = 16,
        ylabelsize = 16,
        titlesize = 18,
    ),
    size = (800, 600),
)

# --- Figure 1: Local Structural Profile ---

println("Generating Figure 1: Local structural profile...")

metrics = CSV.read(joinpath(RES_DIR, "local_metrics.csv"), DataFrame)

fig1 = Figure(size = (1000, 400))

metric_names = ["connectance", "max_kcore", "mean_in_degree", "max_betweenness"]
metric_labels = ["Connectance", "Max K-core", "Mean In-degree", "Max Betweenness"]
colors = [:steelblue, :coral, :seagreen]

for (j, (col, label)) in enumerate(zip(metric_names, metric_labels))
    ax = Axis(fig1[1, j]; ylabel = label, xticks = (1:3, metrics.site))
    barplot!(ax, 1:3, metrics[!, col]; color = colors)
end

Label(fig1[0, :], "Local Structural Profiles", fontsize = 20, font = :bold)

save(joinpath(FIG_DIR, "fig1_structural_profile.png"), fig1, px_per_unit = 3)
save(joinpath(FIG_DIR, "fig1_structural_profile.pdf"), fig1)
println("  Saved fig1_structural_profile.{png,pdf}")

# --- Figure 2: K-core Architecture ---

println("Generating Figure 2: K-core shell architecture...")

kcore = CSV.read(joinpath(RES_DIR, "kcore_composition.csv"), DataFrame)

fig2 = Figure(size = (800, 500))
ax2 = Axis(fig2[1, 1];
    xlabel = "K-core Shell",
    ylabel = "Number of Species",
    title = "K-core Shell Architecture"
)

site_names = unique(kcore.site)
offsets = [-0.25, 0.0, 0.25]
for (i, site) in enumerate(site_names)
    sub = filter(:site => ==(site), kcore)
    barplot!(ax2, sub.shell .+ offsets[i], sub.n_species;
        width = 0.23, color = colors[i], label = site)
end
axislegend(ax2; position = :rt)

save(joinpath(FIG_DIR, "fig2_kcore_architecture.png"), fig2, px_per_unit = 3)
save(joinpath(FIG_DIR, "fig2_kcore_architecture.pdf"), fig2)
println("  Saved fig2_kcore_architecture.{png,pdf}")

# --- Figure 3: Robustness Curves ---

println("Generating Figure 3: Robustness stress tests...")

rob = CSV.read(joinpath(RES_DIR, "robustness_curves.csv"), DataFrame)

fig3 = Figure(size = (1000, 400))
site_names = unique(rob.site)
strategy_colors = Dict(
    "random" => :gray60,
    "degree" => :steelblue,
    "betweenness" => :coral,
    "kcore" => :seagreen,
)

for (i, site) in enumerate(site_names)
    ax = Axis(fig3[1, i];
        xlabel = "Fraction Removed",
        ylabel = i == 1 ? "Largest Component" : "",
        title = site,
        limits = (0, 1, 0, 1)
    )
    hlines!(ax, [0.5]; color = :black, linestyle = :dash, linewidth = 0.5)

    sub_site = filter(:site => ==(site), rob)
    for strat in unique(sub_site.strategy)
        sub = filter(:strategy => ==(strat), sub_site)
        lines!(ax, sub.fraction_removed, sub.metric_value;
            color = get(strategy_colors, strat, :black),
            linewidth = 2, label = strat)
    end
    i == 3 && axislegend(ax; position = :lb, labelsize = 10)
end

Label(fig3[0, :], "Robustness Under Sequential Removal", fontsize = 20, font = :bold)

save(joinpath(FIG_DIR, "fig3_robustness_curves.png"), fig3, px_per_unit = 3)
save(joinpath(FIG_DIR, "fig3_robustness_curves.pdf"), fig3)
println("  Saved fig3_robustness_curves.{png,pdf}")

# --- Figure 4: Spectral Trajectory (Silent Catastrophe) ---

println("Generating Figure 4: Spectral tipping point...")

spec = CSV.read(joinpath(RES_DIR, "spectral_trajectories.csv"), DataFrame)

fig4 = Figure(size = (800, 500))
ax4 = Axis(fig4[1, 1];
    xlabel = "Removal Step",
    ylabel = "Dominant Eigenvalue (Real Part)",
    title = "Spectral Trajectory — Silent Catastrophe"
)
hlines!(ax4, [0.0]; color = :red, linestyle = :dash,
    linewidth = 1.5, label = "Stability Boundary")

for (i, site) in enumerate(unique(spec.site))
    sub = filter(:site => ==(site), spec)
    lines!(ax4, sub.step, sub.dominant_eigenvalue_real;
        color = colors[i], linewidth = 2, label = site)
end
axislegend(ax4; position = :lt)

save(joinpath(FIG_DIR, "fig4_spectral_trajectory.png"), fig4, px_per_unit = 3)
save(joinpath(FIG_DIR, "fig4_spectral_trajectory.pdf"), fig4)
println("  Saved fig4_spectral_trajectory.{png,pdf}")

# --- Figure 5: Regional Connectivity ---

println("Generating Figure 5: Regional connectivity map...")

conn = CSV.read(joinpath(RES_DIR, "connectivity_metrics.csv"), DataFrame)

fig5 = Figure(size = (900, 600))
ax5 = Axis(fig5[1, 1];
    xlabel = "Longitude",
    ylabel = "Latitude",
    title = "Regional Connectivity — Source/Sink/Stepping-Stone",
    aspect = DataAspect()
)

role_colors = Dict(
    "strong_source" => :blue,
    "strong_sink" => :red,
    "stepping_stone" => :orange,
    "mixed" => :purple,
    "isolated" => :gray,
)

for role in unique(conn.role)
    sub = filter(:role => ==(role), conn)
    scatter!(ax5, sub.longitude, sub.latitude;
        color = get(role_colors, role, :gray),
        markersize = 8 .+ 15 .* sub.stepping_stone,
        label = replace(role, "_" => " "))
end
axislegend(ax5; position = :rb)

save(joinpath(FIG_DIR, "fig5_connectivity_map.png"), fig5, px_per_unit = 3)
save(joinpath(FIG_DIR, "fig5_connectivity_map.pdf"), fig5)
println("  Saved fig5_connectivity_map.{png,pdf}")

# --- Figure 6: Cross-Scale Synthesis ---

println("Generating Figure 6: Cross-scale synthesis...")

synth = CSV.read(joinpath(RES_DIR, "synthesis_table.csv"), DataFrame)

fig6 = Figure(size = (800, 600))
ax6 = Axis(fig6[1, 1];
    xlabel = "Regional Centrality",
    ylabel = "Local Fragility",
    title = "Cross-Scale Risk Classification"
)

# Draw quadrant boundaries
vlines!(ax6, [0.5]; color = :gray, linestyle = :dash)
hlines!(ax6, [0.0]; color = :gray, linestyle = :dash)

cat_colors = Dict(
    "fragile_central" => :red,
    "fragile_peripheral" => :orange,
    "robust_central" => :steelblue,
    "robust_peripheral" => :green,
)

for cat in unique(synth.category)
    sub = filter(:category => ==(cat), synth)
    scatter!(ax6, sub.centrality, sub.fragility;
        color = get(cat_colors, cat, :gray),
        markersize = 20,
        label = replace(cat, "_" => " "))
end

# Label points with site names
for row in eachrow(synth)
    text!(ax6, row.centrality, row.fragility;
        text = " " * row.site,
        fontsize = 12, align = (:left, :center))
end

# Quadrant labels
text!(ax6, 0.75, 0.1; text = "FRAGILE\nCENTRAL", fontsize = 10,
    color = (:red, 0.3), align = (:center, :center))
text!(ax6, 0.25, 0.1; text = "FRAGILE\nPERIPHERAL", fontsize = 10,
    color = (:orange, 0.3), align = (:center, :center))
text!(ax6, 0.75, -0.2; text = "ROBUST\nCENTRAL", fontsize = 10,
    color = (:steelblue, 0.3), align = (:center, :center))
text!(ax6, 0.25, -0.2; text = "ROBUST\nPERIPHERAL", fontsize = 10,
    color = (:green, 0.3), align = (:center, :center))

axislegend(ax6; position = :lt)

save(joinpath(FIG_DIR, "fig6_synthesis_grid.png"), fig6, px_per_unit = 3)
save(joinpath(FIG_DIR, "fig6_synthesis_grid.pdf"), fig6)
println("  Saved fig6_synthesis_grid.{png,pdf}")

println("\nAll 6 figures generated successfully.")
println("Output directory: $FIG_DIR")
