# 02_build_food_webs.jl — Parse raw data into FoodWeb/ConnectivityNetwork objects
#
# Inputs: data/raw/ (Dryad files)
# Outputs: data/processed/ (JLD2 serialized objects)

using EcoRiskNetworks
using JLD2
using Random

const RAW_DIR = joinpath(@__DIR__, "..", "data", "raw")
const PROC_DIR = joinpath(@__DIR__, "..", "data", "processed")

mkpath(PROC_DIR)

# --- Build food webs from Dryad data ---

const SITES = [
    (name = "Cayman",  xlsx = "857470.item.1.xlsx", dat = "857470.item.5.dat"),
    (name = "Cuba",    xlsx = "857470.item.2.xlsx", dat = "857470.item.6.dat"),
    (name = "Jamaica", xlsx = "857470.item.3.xlsx", dat = "857470.item.7.dat"),
]

food_webs = FoodWeb[]

println("Building food webs...")
for site in SITES
    fw = load_foodweb_from_dryad(
        joinpath(RAW_DIR, site.xlsx),
        joinpath(RAW_DIR, site.dat);
        site_name = site.name,
        guild_key_path = joinpath(RAW_DIR, "857470.item.4.xlsx")
    )
    push!(food_webs, fw)
    println("  $(site.name): $(nspecies(fw)) guilds, $(nlinks(fw)) links, " *
            "connectance=$(round(connectance(fw), digits=4))")
end

# --- Build connectivity network ---

tnc_zip = joinpath(RAW_DIR, "Reef_Units_Connection_Summary.zip")

if isfile(tnc_zip)
    println("\nLoading TNC connectivity data...")
    cn = load_connectivity_from_tnc(tnc_zip)
    println("  $(nunits(cn)) reef units loaded")
else
    println("\nTNC data not available. Generating synthetic connectivity network...")
    println("  Using realistic Greater Antilles reef coordinates")

    rng = MersenneTwister(42)
    # --- Realistic reef coordinates clustered around actual Greater Antilles ---
    reef_coords = [
        # Cayman cluster (6 pts): Grand Cayman, Little Cayman, Cayman Brac
        (-81.25, 19.30),  # Grand Cayman W
        (-81.10, 19.35),  # Grand Cayman E
        (-81.20, 19.28),  # Grand Cayman S
        (-79.97, 19.69),  # Little Cayman
        (-79.88, 19.73),  # Cayman Brac W
        (-79.78, 19.71),  # Cayman Brac E

        # Cuba north coast (14 pts)
        (-84.10, 22.70),  # Cabo San Antonio
        (-83.50, 22.90),  # Maria la Gorda
        (-82.80, 23.05),  # Pinar del Rio coast
        (-82.40, 23.10),  # Havana W
        (-82.00, 23.15),  # Havana E
        (-81.50, 23.10),  # Matanzas
        (-81.00, 23.05),  # Varadero
        (-80.50, 22.90),  # Cayo Coco W
        (-80.00, 22.80),  # Cayo Coco E
        (-79.50, 22.70),  # Cayo Guillermo
        (-79.00, 22.50),  # Camaguey coast
        (-78.50, 22.40),  # Holguin coast
        (-78.00, 22.30),  # Nipe Bay
        (-77.50, 21.80),  # Santiago approach

        # Cuba south coast (6 pts)
        (-82.50, 21.50),  # Isla de Juventud N
        (-82.60, 21.40),  # Isla de Juventud S
        (-81.80, 21.60),  # Cienfuegos
        (-80.80, 21.40),  # Trinidad coast
        (-79.80, 20.80),  # Camagüey south
        (-77.80, 20.00),  # Santiago south

        # Jamaica (9 pts)
        (-78.30, 18.50),  # Negril
        (-78.00, 18.40),  # Montego Bay
        (-77.60, 18.20),  # Falmouth
        (-77.30, 18.10),  # Discovery Bay
        (-76.80, 18.00),  # Ocho Rios
        (-76.50, 17.90),  # Port Maria
        (-76.30, 17.85),  # Port Antonio
        (-76.80, 17.70),  # Kingston S
        (-77.00, 17.80),  # Black River S

        # Bahamas fringe / Turks (7 pts)
        (-75.50, 22.00),  # Great Inagua N
        (-75.30, 21.80),  # Great Inagua S
        (-74.50, 21.50),  # Turks W
        (-74.30, 21.40),  # Turks E
        (-75.80, 22.50),  # Ragged Islands
        (-76.00, 22.80),  # Long Island
        (-76.50, 23.00),  # Exuma Sound

        # Isolated offshore (4 pts)
        (-80.00, 19.50),  # Rosalind Bank (isolated)
        (-82.00, 17.50),  # Pedro Bank (isolated)
        (-78.50, 19.00),  # Navassa region (isolated)
        (-83.00, 18.00),  # Serranilla Bank (isolated)
    ]

    n_units = length(reef_coords)
    unit_ids = ["reef_$(lpad(i, 3, '0'))" for i in 1:n_units]

    coords = hcat(
        [c[1] for c in reef_coords],
        [c[2] for c in reef_coords]
    )

    # --- Define island clusters for within-cluster connectivity boost ---
    clusters = Dict(
        :cayman => 1:6,
        :cuba_north => 7:20,
        :cuba_south => 21:26,
        :jamaica => 27:35,
        :bahamas => 36:42,
        :isolated => 43:46,
    )

    function same_cluster(i, j, clusters)
        for (_, members) in clusters
            if i in members && j in members
                return true
            end
        end
        return false
    end

    # --- Distance-decay with heterogeneous structure ---
    W = zeros(n_units, n_units)
    scale = 1.5  # shorter scale for genuine disconnection
    for i in 1:n_units, j in 1:n_units
        i == j && continue

        d = sqrt((coords[i,1] - coords[j,1])^2 +
                 (coords[i,2] - coords[j,2])^2)
        p = exp(-d / scale) * (0.5 + 0.5 * rand(rng))

        # Cluster-internal boost (2-3x)
        if same_cluster(i, j, clusters)
            p *= 2.0 + rand(rng)
        end

        # Westward dispersal bias (Caribbean Current direction)
        if coords[j,1] < coords[i,1]  # j is west of i
            p *= 1.3
        end

        # Isolated nodes: strongly attenuate
        if i in clusters[:isolated] || j in clusters[:isolated]
            p *= 0.1
        end

        # Sharper threshold
        W[i, j] = p > 0.05 ? min(p, 1.0) : 0.0
    end

    cn = ConnectivityNetwork(W, unit_ids;
        coordinates = coords,
        metadata = Dict{String,Any}(
            "source" => "synthetic",
            "note" => "Realistic Greater Antilles reef coordinates " *
                      "with distance-decay, cluster boost, and " *
                      "Caribbean Current bias",
            "n_units" => n_units
        )
    )

    # Print connectivity statistics
    n_edges = count(W .> 0)
    density = n_edges / (n_units * (n_units - 1))
    println("  $(nunits(cn)) synthetic reef units created")
    println("  $(n_edges) connections (density=$(round(density, digits=3)))")

    # Count isolated nodes (no connections above threshold)
    n_isolated = count(
        i -> all(W[i, :] .== 0) && all(W[:, i] .== 0),
        1:n_units
    )
    println("  $(n_isolated) truly isolated nodes")
end

# --- Map food web sites to connectivity units ---
# Assign sites to representative units in their geographic cluster

site_to_unit = Dict{String,Int}()
if cn.metadata["source"] == "synthetic"
    # Cayman → first Cayman reef unit
    site_to_unit["Cayman"] = 1
    # Cuba → first Cuba north reef unit
    site_to_unit["Cuba"] = 7
    # Jamaica → first Jamaica reef unit
    site_to_unit["Jamaica"] = 27
    println("\nSite-to-unit mapping (synthetic — geographic):")
else
    # TODO: Geographic matching for real TNC data
    println("\nWARNING: Site-to-unit mapping needs geographic " *
            "matching for real data")
end
for (name, idx) in sort(collect(site_to_unit), by=first)
    println("  $name → $(cn.unit_ids[idx]) " *
            "($(round(cn.coordinates[idx,1], digits=2))°E, " *
            "$(round(cn.coordinates[idx,2], digits=2))°N)")
end

# --- Save to processed/ ---

jldsave(joinpath(PROC_DIR, "food_webs.jld2");
    food_webs = food_webs,
    site_names = [fw.site_name for fw in food_webs]
)

jldsave(joinpath(PROC_DIR, "connectivity.jld2");
    connectivity = cn,
    site_to_unit = site_to_unit
)

println("\nSaved to $(PROC_DIR):")
println("  food_webs.jld2")
println("  connectivity.jld2")
println("\nDone.")
