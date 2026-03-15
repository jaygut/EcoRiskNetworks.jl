# 01_fetch_data.jl — Download and verify source datasets
#
# RiverDNA: Blackman et al. (2022) — eDNA metabarcoding of Swiss rivers
# eDITH-thur: Machler et al. (2020) — Site coordinates for Thur catchment

using Dates
using Downloads
using SHA
using TOML

const RAW_DIR = joinpath(@__DIR__, "..", "data", "raw")
const META_DIR = joinpath(@__DIR__, "..", "data", "metadata")

mkpath(RAW_DIR)
mkpath(META_DIR)

# --- RiverDNA data (Blackman et al.) ---

const RIVERDNA_BASE =
    "https://raw.githubusercontent.com/" *
    "RosettaBlackman/RiverDNA/main"

const RIVERDNA_FILES = [
    "River_DNA.csv",  # eDNA detection data (~69 sites)
    "DMat.csv",       # Metaweb adjacency (~400x400)
    "Link.csv",       # Named predator-prey pairs
    "Func.csv",       # Functional trait data
]

# --- eDITH-thur coordinate data (Machler et al.) ---

const EDITH_BASE =
    "https://raw.githubusercontent.com/" *
    "lucarraro/eDITH-thur/master/data"

const EDITH_FILES = [
    "SitesFunWorks_coordinates.xlsx",
]

# --- Download helper ---

function download_file(url::String, dest::String, label::String)
    if isfile(dest) && filesize(dest) > 0
        println("  $label — already exists " *
                "($(filesize(dest)) bytes)")
        return false  # not freshly downloaded
    end
    println("  Downloading $label...")
    Downloads.download(url, dest)
    println("  -> $(filesize(dest)) bytes")
    return true  # freshly downloaded
end

# --- Download RiverDNA files ---

println("Downloading RiverDNA data (Blackman et al.)...")
fresh_download = false
for fname in RIVERDNA_FILES
    fpath = joinpath(RAW_DIR, fname)
    url = "$RIVERDNA_BASE/$fname"
    dl = download_file(url, fpath, fname)
    global fresh_download = fresh_download || dl
end

# --- Download eDITH-thur files ---

println("\nDownloading eDITH-thur data (Machler et al.)...")
for fname in EDITH_FILES
    fpath = joinpath(RAW_DIR, fname)
    url = "$EDITH_BASE/$fname"
    dl = download_file(url, fpath, fname)
    global fresh_download = fresh_download || dl
end

# --- Compute or verify checksums ---

checksums_path = joinpath(META_DIR, "checksums.toml")

function compute_checksum(fpath::String)
    return bytes2hex(sha256(read(fpath)))
end

if fresh_download || !isfile(checksums_path) ||
        filesize(checksums_path) < 100
    # Compute and write fresh checksums
    println("\nComputing SHA-256 checksums...")
    checksums = Dict{String,Any}()

    checksums["riverdna"] = Dict{String,String}()
    for fname in RIVERDNA_FILES
        fpath = joinpath(RAW_DIR, fname)
        if isfile(fpath)
            h = compute_checksum(fpath)
            checksums["riverdna"][fname] = h
            println("  $fname: $(h[1:16])...")
        end
    end

    checksums["edith_thur"] = Dict{String,String}()
    for fname in EDITH_FILES
        fpath = joinpath(RAW_DIR, fname)
        if isfile(fpath)
            h = compute_checksum(fpath)
            checksums["edith_thur"][fname] = h
            println("  $fname: $(h[1:16])...")
        end
    end

    open(checksums_path, "w") do io
        println(io, "# SHA-256 checksums for raw data files")
        println(io, "# Computed by 01_fetch_data.jl")
        println(io)
        TOML.print(io, checksums)
    end
    println("\nChecksums written to $checksums_path")
else
    # Verify existing checksums
    println("\nVerifying existing checksums...")
    checksums = TOML.parsefile(checksums_path)
    all_ok = true

    for section in ["riverdna", "edith_thur"]
        if !haskey(checksums, section)
            continue
        end
        for (fname, expected) in checksums[section]
            fpath = joinpath(RAW_DIR, fname)
            if !isfile(fpath)
                println("  MISSING: $fname")
                all_ok = false
                continue
            end
            actual = compute_checksum(fpath)
            if actual == expected
                println("  OK: $fname")
            else
                println("  MISMATCH: $fname")
                println("    expected: $expected")
                println("    actual:   $actual")
                all_ok = false
            end
        end
    end

    if all_ok
        println("\nAll checksums verified.")
    else
        println("\nWARNING: Some checksums failed. " *
                "Delete raw files and re-run to fix.")
    end
end

# --- Write provenance metadata ---

provenance_path = joinpath(META_DIR, "provenance.toml")

provenance = Dict{String,Any}(
    "riverdna" => Dict{String,Any}(
        "title" => "RiverDNA: Large-scale monitoring of " *
                   "river biodiversity using eDNA " *
                   "metabarcoding",
        "authors" => "Blackman et al.",
        "year" => 2022,
        "doi" => "10.1101/2022.05.18.492389",
        "repository" => "https://github.com/" *
                        "RosettaBlackman/RiverDNA",
        "license" => "CC-BY-4.0",
        "files" => RIVERDNA_FILES,
        "retrieval_date" => string(Dates.today()),
        "description" => "eDNA metabarcoding of Swiss " *
            "river invertebrate communities across " *
            "~69 sites in Thur, Necker, and Glatt rivers",
    ),
    "edith_thur" => Dict{String,Any}(
        "title" => "Sampling and data analysis for " *
                   "large-scale, multi-taxa biodiversity " *
                   "assessment in rivers",
        "authors" => "Machler et al.",
        "year" => 2020,
        "doi" => "10.1101/2020.02.06.937789",
        "repository" => "https://github.com/" *
                        "lucarraro/eDITH-thur",
        "license" => "CC-BY-4.0",
        "files" => EDITH_FILES,
        "retrieval_date" => string(Dates.today()),
        "description" => "Site coordinates for Swiss " *
            "river biodiversity survey stations",
    ),
)

open(provenance_path, "w") do io
    println(io, "# Data provenance for Swiss river " *
                "network case study")
    println(io, "# Auto-generated by 01_fetch_data.jl")
    println(io)
    TOML.print(io, provenance)
end
println("\nProvenance written to $provenance_path")

# --- Summary ---

all_files = vcat(RIVERDNA_FILES, EDITH_FILES)
n_present = count(
    f -> isfile(joinpath(RAW_DIR, f)),
    all_files
)
println("\nSummary: $n_present / $(length(all_files)) " *
        "files present in $RAW_DIR")
println("Done.")
