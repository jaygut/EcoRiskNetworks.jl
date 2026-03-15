# 02_build_food_webs.jl — Parse raw data into FoodWeb / ConnectivityNetwork
#
# Inputs:  data/raw/ (RiverDNA + eDITH-thur files)
# Outputs: data/processed/food_webs.jld2, connectivity.jld2
#
# Data orientation (CRITICAL, verified against Link.csv):
#   DMat[i,j] = 1 means genus i is consumed by genus j
#   (e.g., DMat[Detritus, Antocha] = 1 matches
#    Link.csv: consumer=Antocha, resource=Detritus)
#   FoodWeb expects adj[prey, pred] = 1 -- same convention
#     -> NO transpose needed

using EcoRiskNetworks
using JLD2
using CSV
using DataFrames
using XLSX
using Random
using Statistics
using SparseArrays

const RAW_DIR = joinpath(@__DIR__, "..", "data", "raw")
const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")

mkpath(PROC_DIR)

# ============================================================
# 1. Load eDNA detection data and filter to Spring season
# ============================================================

println("Loading River_DNA.csv...")
dna_df = CSV.read(
    joinpath(RAW_DIR, "River_DNA.csv"),
    DataFrame
)
println("  $(nrow(dna_df)) rows, $(ncol(dna_df)) columns")
println("  Columns: $(names(dna_df))")

# Identify key columns (robust to minor naming variants)
season_col = nothing
site_col = nothing
river_col = nothing
genus_col = nothing

for col in names(dna_df)
    lc = lowercase(col)
    if occursin("season", lc)
        global season_col = col
    elseif occursin("site", lc) && !occursin("river", lc)
        global site_col = col
    elseif occursin("river", lc) || occursin("catch", lc)
        global river_col = col
    elseif occursin("genus", lc) || occursin("taxon", lc)
        global genus_col = col
    end
end

# Fallback: if no genus column, assume wide format
# with genus names as columns after metadata columns
is_wide_format = isnothing(genus_col)

if !isnothing(season_col)
    seasons = unique(dna_df[!, season_col])
    println("  Seasons found: $seasons")
    # Filter to Spring
    spring_label = nothing
    for s in seasons
        if occursin("pring", string(s)) ||
                occursin("SPRING", string(s)) ||
                string(s) == "Spring"
            global spring_label = s
            break
        end
    end
    if isnothing(spring_label)
        # Take first season as fallback
        spring_label = first(seasons)
        println("  WARNING: No 'Spring' label found, " *
                "using '$spring_label'")
    end
    spring_df = filter(
        row -> row[season_col] == spring_label,
        dna_df
    )
    println("  Filtered to $spring_label: " *
            "$(nrow(spring_df)) rows")
else
    println("  WARNING: No season column found, " *
            "using all rows")
    spring_df = dna_df
end

# ============================================================
# 2. Extract site-genus presence data
# ============================================================

# Build a site identifier combining river and site number
function make_site_id(row, site_col, river_col)
    parts = String[]
    if !isnothing(river_col) && hasproperty(row, river_col)
        push!(parts, string(row[river_col]))
    end
    if !isnothing(site_col) && hasproperty(row, site_col)
        push!(parts, string(row[site_col]))
    end
    if isempty(parts)
        return "unknown"
    end
    return join(parts, "_")
end

# Detect genera present at each site
site_genera = Dict{String,Set{String}}()
site_river = Dict{String,String}()  # track river per site

if is_wide_format
    # Wide format: columns are genera, values are detections
    # Identify metadata vs genus columns
    meta_cols = String[]
    for col in names(spring_df)
        lc = lowercase(col)
        if any(k -> occursin(k, lc),
               ["site", "river", "catch", "season",
                "date", "sample", "replicate", "lat",
                "lon", "id", "code", "region"])
            push!(meta_cols, col)
        end
    end
    genus_cols = setdiff(names(spring_df), meta_cols)
    println("  Wide format: $(length(meta_cols)) metadata " *
            "cols, $(length(genus_cols)) genus cols")

    for row in eachrow(spring_df)
        sid = make_site_id(row, site_col, river_col)
        if !haskey(site_genera, sid)
            site_genera[sid] = Set{String}()
        end
        if !isnothing(river_col) &&
                hasproperty(row, river_col)
            site_river[sid] = string(row[river_col])
        end
        for gc in genus_cols
            val = row[gc]
            if !ismissing(val) && val isa Number && val > 0
                push!(site_genera[sid], gc)
            elseif !ismissing(val) && val isa String &&
                    lowercase(val) != "0" &&
                    lowercase(val) != "false" &&
                    val != ""
                push!(site_genera[sid], gc)
            end
        end
    end
else
    # Long format: one row per site-genus detection
    for row in eachrow(spring_df)
        sid = make_site_id(row, site_col, river_col)
        if !haskey(site_genera, sid)
            site_genera[sid] = Set{String}()
        end
        if !isnothing(river_col) &&
                hasproperty(row, river_col)
            site_river[sid] = string(row[river_col])
        end
        g = string(row[genus_col])
        if !ismissing(g) && g != "" && g != "NA"
            push!(site_genera[sid], g)
        end
    end
end

n_sites = length(site_genera)
genus_counts = [length(v) for v in values(site_genera)]
println("\n  $n_sites unique sites after grouping")
println("  Genera per site: min=$(minimum(genus_counts))" *
        ", median=$(round(Int, median(genus_counts)))" *
        ", max=$(maximum(genus_counts))")

# ============================================================
# 3. Load metaweb (DMat.csv)
# ============================================================

println("\nLoading DMat.csv (metaweb)...")
dmat_df = CSV.read(
    joinpath(RAW_DIR, "DMat.csv"), DataFrame
)

# First column may be genus names (row index)
first_col = names(dmat_df)[1]
if eltype(dmat_df[!, first_col]) <: AbstractString
    metaweb_genera = string.(dmat_df[!, first_col])
    dmat_matrix = Matrix{Int}(
        dmat_df[!, names(dmat_df)[2:end]]
    )
else
    # All numeric — column names are genera
    metaweb_genera = names(dmat_df)
    dmat_matrix = Matrix{Int}(dmat_df)
end

n_meta = size(dmat_matrix, 1)
n_links_meta = count(dmat_matrix .!= 0)
println("  Metaweb: $n_meta genera, $n_links_meta links")
println("  Connectance: " *
        "$(round(n_links_meta / n_meta^2, digits=4))")

# Clean genus names: strip whitespace and UTF-8 BOM
metaweb_genera = strip.(metaweb_genera)
metaweb_genera = [replace(g, "\ufeff" => "") for g in metaweb_genera]

# Build genus name -> index lookup
genus_to_idx = Dict{String,Int}()
for (i, g) in enumerate(metaweb_genera)
    genus_to_idx[g] = i
end

# ============================================================
# 4. Build local food webs per site
# ============================================================

println("\nBuilding local food webs...")
food_webs = FoodWeb[]
site_ids_used = String[]

# Sort sites for reproducibility
sorted_sites = sort(collect(keys(site_genera)))

for sid in sorted_sites
    genera = site_genera[sid]

    # Match genera to metaweb
    matched = String[]
    for g in genera
        # Try exact match first
        if haskey(genus_to_idx, g)
            push!(matched, g)
        else
            # Try case-insensitive match
            for mg in metaweb_genera
                if lowercase(mg) == lowercase(g)
                    push!(matched, mg)
                    break
                end
            end
        end
    end

    if length(matched) < 5
        continue  # skip depauperate sites
    end

    # Subset metaweb to matched genera
    idxs = [genus_to_idx[g] for g in matched]
    sort!(idxs)
    local_names = metaweb_genera[idxs]
    local_dmat = dmat_matrix[idxs, idxs]

    # DMat is ALREADY in prey-predator orientation:
    # DMat[i,j]=1 means i is consumed by j (verified
    # against Link.csv: DMat[Detritus, Antocha]=1 and
    # Link.csv says consumer=Antocha, resource=Detritus)
    # FoodWeb wants adj[i,j]=1 means i consumed by j
    # So: NO transpose needed.
    adj = Matrix{Int}(local_dmat)

    # Remove isolated nodes (no prey and no predators)
    has_links = vec(
        (sum(adj, dims=2) .> 0) .|
        (sum(adj, dims=1)' .> 0)
    )
    connected_idxs = findall(has_links)

    if length(connected_idxs) < 5
        continue  # skip if too few connected species
    end

    adj_clean = adj[connected_idxs, connected_idxs]
    names_clean = local_names[connected_idxs]

    fw = FoodWeb(
        adj_clean,
        names_clean;
        site_name = sid,
        metadata = Dict{String,Any}(
            "river" => get(site_river, sid, "unknown"),
            "n_genera_detected" => length(genera),
            "n_genera_in_metaweb" => length(matched),
            "n_connected" => length(connected_idxs),
        )
    )
    push!(food_webs, fw)
    push!(site_ids_used, sid)
end

println("  Built $(length(food_webs)) food webs " *
        "from $n_sites candidate sites")
if !isempty(food_webs)
    sizes = [nspecies(fw) for fw in food_webs]
    println("  Species per web: " *
            "min=$(minimum(sizes)), " *
            "median=$(round(Int, median(sizes))), " *
            "max=$(maximum(sizes))")
    links = [nlinks(fw) for fw in food_webs]
    println("  Links per web: " *
            "min=$(minimum(links)), " *
            "median=$(round(Int, median(links))), " *
            "max=$(maximum(links))")
end

# ============================================================
# 5. Build dendritic river connectivity network
# ============================================================

println("\nBuilding dendritic river connectivity...")

n_webs = length(food_webs)
rng = MersenneTwister(42)

# Assign each food web site to a river
rivers = [get(site_river, sid, "unknown")
           for sid in site_ids_used]
unique_rivers = sort(unique(rivers))
println("  Rivers: $unique_rivers")

# Group sites by river
river_sites = Dict{String,Vector{Int}}()
for (i, r) in enumerate(rivers)
    if !haskey(river_sites, r)
        river_sites[r] = Int[]
    end
    push!(river_sites[r], i)
end

# --- Generate realistic Swiss coordinates ---
# Thur catchment: roughly 47.3-47.6 N, 8.6-9.4 E
# Thur flows E -> W; Necker and Glatt are tributaries

coords = zeros(n_webs, 2)  # col 1 = lon, col 2 = lat

function safe_range(a, b, n)
    n <= 1 ? [a] : collect(range(a, b; length=n))
end

for (river_name, idxs) in river_sites
    n_r = length(idxs)
    lr = lowercase(river_name)

    if occursin("thur", lr)
        lons = safe_range(9.35, 8.75, n_r)
        lats = safe_range(47.50, 47.58, n_r)
    elseif occursin("necker", lr) || occursin("neck", lr)
        lons = safe_range(9.22, 9.12, n_r)
        lats = safe_range(47.30, 47.48, n_r)
    elseif occursin("glatt", lr)
        lons = safe_range(8.85, 8.72, n_r)
        lats = safe_range(47.32, 47.50, n_r)
    else
        lons = safe_range(9.0, 8.9, n_r)
        lats = safe_range(47.45, 47.50, n_r)
    end

    # Add small random jitter for realism
    for (k, i) in enumerate(idxs)
        coords[i, 1] = lons[k] + 0.01 * randn(rng)
        coords[i, 2] = lats[k] + 0.005 * randn(rng)
    end
end

# --- Build connectivity matrix ---
# Within-river: exponential decay with flow distance
# Downstream bias 1.3x, upstream 0.3x
# Inter-catchment: weak links (0.05x) at confluence

W = zeros(n_webs, n_webs)
scale = 0.15  # distance decay scale in degrees

for i in 1:n_webs, j in 1:n_webs
    i == j && continue

    d = sqrt(
        (coords[i,1] - coords[j,1])^2 +
        (coords[i,2] - coords[j,2])^2
    )

    same_river = (rivers[i] == rivers[j])

    if same_river
        # Within-river connectivity
        p = exp(-d / scale)

        # Determine flow direction
        # In Swiss rivers, higher longitude = further
        # upstream (Thur flows E->W)
        lr = lowercase(rivers[i])
        if occursin("thur", lr)
            # Thur flows E -> W: downstream = decreasing
            # lon
            downstream = coords[j,1] < coords[i,1]
        else
            # Tributaries flow S -> N toward Thur:
            # downstream = increasing lat
            downstream = coords[j,2] > coords[i,2]
        end

        if downstream
            p *= 1.3  # downstream dispersal bias
        else
            p *= 0.3  # upstream is harder
        end
    else
        # Inter-catchment: weak links near confluences
        p = exp(-d / scale) * 0.05
    end

    # Add mild stochastic noise
    p *= (0.8 + 0.4 * rand(rng))

    # Threshold at 0.01
    W[i, j] = p > 0.01 ? min(p, 1.0) : 0.0
end

unit_ids = ["site_$(lpad(i, 3, '0'))"
            for i in 1:n_webs]

cn = ConnectivityNetwork(
    W, unit_ids;
    coordinates = coords,
    metadata = Dict{String,Any}(
        "source" => "synthetic_dendritic",
        "note" => "Dendritic Swiss river network with " *
                  "exponential flow-distance decay, " *
                  "downstream bias (1.3x), upstream " *
                  "attenuation (0.3x), and weak " *
                  "inter-catchment links (0.05x)",
        "n_units" => n_webs,
        "rivers" => unique_rivers,
    )
)

n_edges = count(W .> 0)
density = n_edges / (n_webs * (n_webs - 1))
println("  $(nunits(cn)) connectivity units created")
println("  $n_edges directed edges " *
        "(density=$(round(density, digits=3)))")

# ============================================================
# 6. Build 1:1 site-to-unit mapping
# ============================================================

site_to_unit = Dict{String,Int}()
for (i, sid) in enumerate(site_ids_used)
    site_to_unit[sid] = i
end

println("\nSite-to-unit mapping (1:1):")
for (name, idx) in sort(
        collect(site_to_unit), by=first)
    println("  $name -> $(unit_ids[idx]) " *
            "($(round(coords[idx,1], digits=3))E, " *
            "$(round(coords[idx,2], digits=3))N)")
end

# ============================================================
# 7. Save to processed/
# ============================================================

jldsave(joinpath(PROC_DIR, "food_webs.jld2");
    food_webs = food_webs,
    site_names = site_ids_used
)

jldsave(joinpath(PROC_DIR, "connectivity.jld2");
    connectivity = cn,
    site_to_unit = site_to_unit
)

println("\nSaved to $PROC_DIR:")
println("  food_webs.jld2")
println("  connectivity.jld2")

# ============================================================
# 8. Validation
# ============================================================

println("\n" * "="^60)
println("VALIDATION SUMMARY")
println("="^60)

println("\nFood webs: $(length(food_webs))")
if !isempty(food_webs)
    sizes = [nspecies(fw) for fw in food_webs]
    println("  Species: min=$(minimum(sizes)), " *
            "median=$(round(Int, median(sizes))), " *
            "max=$(maximum(sizes))")
    println("  Connectance range: " *
            "$(round(minimum(connectance.(food_webs)),
                     digits=4)) - " *
            "$(round(maximum(connectance.(food_webs)),
                     digits=4))")
end

println("\nConnectivity: $(nunits(cn)) units, " *
        "$n_edges edges")
println("  Coordinate bounds: " *
        "lon=[$(round(minimum(coords[:,1]), digits=2)), " *
        "$(round(maximum(coords[:,1]), digits=2))], " *
        "lat=[$(round(minimum(coords[:,2]), digits=2)), " *
        "$(round(maximum(coords[:,2]), digits=2))]")

# Verify known predator-prey pairs from Link.csv
link_path = joinpath(RAW_DIR, "Link.csv")
if isfile(link_path)
    println("\nVerifying predator-prey pairs from Link.csv...")
    link_df = CSV.read(link_path, DataFrame)
    println("  Link.csv: $(nrow(link_df)) named links")
    println("  Columns: $(names(link_df))")

    # Show a few sample pairs
    n_show = min(5, nrow(link_df))
    println("  Sample pairs:")
    for i in 1:n_show
        row = link_df[i, :]
        cols = names(link_df)
        if length(cols) >= 2
            println("    $(row[cols[1]]) -> $(row[cols[2]])")
        end
    end

    # Check if these pairs appear in our food webs
    if length(names(link_df)) >= 2
        pred_col = names(link_df)[1]
        prey_col = names(link_df)[2]
        n_verified = Ref(0)
        n_checked = Ref(0)
        for row in eachrow(link_df)
            pred = string(row[pred_col])
            prey = string(row[prey_col])
            for fw in food_webs
                sn = fw.species_names
                pi = findfirst(==(pred), sn)
                ri = findfirst(==(prey), sn)
                if !isnothing(pi) && !isnothing(ri)
                    n_checked[] += 1
                    # adj[prey, pred] = 1
                    if fw.adjacency[ri, pi] != 0
                        n_verified[] += 1
                    end
                    break
                end
            end
        end
        println("  Checked $(n_checked[]) pairs found " *
                "in food webs: $(n_verified[]) verified")
    end
end

println("\nDone.")
