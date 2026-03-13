# 01_fetch_data.jl — Download and verify source datasets
#
# Dryad food webs: DOI 10.5061/dryad.c213h (via Zenodo mirror)
# TNC connectivity: http://tnc.usm.edu/connectivity/ (currently offline)

using Downloads
using SHA
using TOML

const RAW_DIR = joinpath(@__DIR__, "..", "data", "raw")
const META_DIR = joinpath(@__DIR__, "..", "data", "metadata")

mkpath(RAW_DIR)

# --- Dryad food web data (Zenodo mirror) ---

const ZENODO_BASE = "https://zenodo.org/api/records/4992536/files"

const DRYAD_FILES = [
    "857470.item.1.xlsx",  # Cayman guild descriptions
    "857470.item.2.xlsx",  # Cuba guild descriptions
    "857470.item.3.xlsx",  # Jamaica guild descriptions
    "857470.item.4.xlsx",  # Master guild key
    "857470.item.5.dat",   # Cayman adjacency matrix (265×265)
    "857470.item.6.dat",   # Cuba adjacency matrix (265×265)
    "857470.item.7.dat",   # Jamaica adjacency matrix (265×265)
]

println("Downloading Dryad food web data from Zenodo mirror...")
for fname in DRYAD_FILES
    fpath = joinpath(RAW_DIR, fname)
    if isfile(fpath) && filesize(fpath) > 0
        println("  $fname — already exists ($(filesize(fpath)) bytes)")
    else
        url = "$ZENODO_BASE/$fname/content"
        println("  Downloading $fname...")
        Downloads.download(url, fpath)
        println("  -> $(filesize(fpath)) bytes")
    end
end

# --- Verify checksums ---

println("\nVerifying checksums...")
checksums = TOML.parsefile(joinpath(META_DIR, "checksums.toml"))
all_ok = true
for (fname, expected) in checksums["dryad"]
    fpath = joinpath(RAW_DIR, fname)
    if !isfile(fpath)
        println("  MISSING: $fname")
        global all_ok = false
        continue
    end
    actual = bytes2hex(sha256(read(fpath)))
    if actual == expected
        println("  OK: $fname")
    else
        println("  MISMATCH: $fname")
        println("    expected: $expected")
        println("    actual:   $actual")
        global all_ok = false
    end
end

# --- TNC connectivity data ---

println("\nTNC connectivity data:")
println("  Server (tnc.usm.edu) is currently offline.")
println("  To use real connectivity data, manually place")
println("  Reef_Units_Connection_Summary.zip in: $RAW_DIR")
println("  The demo will generate synthetic connectivity data as fallback.")

# --- Summary ---

if all_ok
    println("\nAll Dryad checksums verified. Data is ready.")
else
    println("\nWARNING: Some checksums failed. Re-download may be needed.")
end
