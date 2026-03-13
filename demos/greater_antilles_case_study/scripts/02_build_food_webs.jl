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
    println("  (Use 01_fetch_data.jl notes to obtain real data)")

    # Generate a plausible synthetic Caribbean connectivity network
    # 50 reef units with distance-decay dispersal probabilities
    rng = MersenneTwister(42)
    n_units = 50
    unit_ids = ["reef_$(lpad(i, 3, '0'))" for i in 1:n_units]

    # Random coordinates in Caribbean-ish region
    # Lon: -88 to -74, Lat: 17 to 24
    coords = hcat(
        -88.0 .+ 14.0 .* rand(rng, n_units),
        17.0 .+ 7.0 .* rand(rng, n_units)
    )

    # Distance-decay connectivity: p(i→j) ∝ exp(-d/scale)
    W = zeros(n_units, n_units)
    scale = 3.0  # degrees
    for i in 1:n_units, j in 1:n_units
        i == j && continue
        d = sqrt((coords[i,1] - coords[j,1])^2 + (coords[i,2] - coords[j,2])^2)
        p = exp(-d / scale) * (0.5 + 0.5 * rand(rng))
        W[i, j] = p > 0.01 ? p : 0.0  # threshold low probabilities
    end

    cn = ConnectivityNetwork(W, unit_ids;
        coordinates = coords,
        metadata = Dict{String,Any}(
            "source" => "synthetic",
            "note" => "Distance-decay model with random perturbation",
            "n_units" => n_units
        )
    )
    println("  $(nunits(cn)) synthetic reef units created")
end

# --- Map food web sites to connectivity units ---
# In the synthetic case, assign first 3 units to the 3 sites
# In real data, this requires geographic matching

site_to_unit = Dict{String,Int}()
if cn.metadata["source"] == "synthetic"
    for (i, fw) in enumerate(food_webs)
        site_to_unit[fw.site_name] = i
    end
    println("\nSite-to-unit mapping (synthetic):")
else
    # TODO: Geographic matching for real TNC data
    println("\nWARNING: Site-to-unit mapping needs geographic matching for real data")
end
for (name, idx) in site_to_unit
    println("  $name → $(cn.unit_ids[idx])")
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
