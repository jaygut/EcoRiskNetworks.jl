"""
Data loading, parsing, and provenance tracking.
"""

"""
    load_foodweb_from_dryad(xlsx_path, dat_path; site_name="")

Load a food web from Dryad dataset files.

# Arguments
- `xlsx_path` — path to Excel file with guild/species table
- `dat_path` — path to .dat file with binary adjacency matrix
- `site_name` — name of the site (e.g., "Cayman", "Cuba", "Jamaica")

Returns a `FoodWeb`.
"""
function load_foodweb_from_dryad(
    xlsx_path::AbstractString,
    dat_path::AbstractString;
    site_name::String = ""
)
    error("Not yet implemented — waiting for data format inspection")
end

"""
    load_connectivity_from_tnc(zip_path)

Load the TNC Caribbean reef connectivity network from a ZIP archive.

Returns a `ConnectivityNetwork` with 423 reef units.
"""
function load_connectivity_from_tnc(zip_path::AbstractString)
    error("Not yet implemented — waiting for data format inspection")
end

"""
    verify_checksum(filepath, expected_sha256)

Verify SHA-256 checksum of a file. Returns `true` if match.
"""
function verify_checksum(
    filepath::AbstractString,
    expected_sha256::AbstractString
)
    data = read(filepath)
    actual = bytes2hex(sha256(data))
    return actual == lowercase(expected_sha256)
end

"""
    write_provenance(filepath; doi="", url="", retrieval_date="", checksum="")

Write a provenance record as TOML.
"""
function write_provenance(
    filepath::AbstractString;
    doi::String = "",
    url::String = "",
    retrieval_date::String = "",
    checksum::String = ""
)
    record = Dict(
        "doi" => doi,
        "url" => url,
        "retrieval_date" => retrieval_date,
        "sha256" => checksum
    )
    open(filepath, "w") do f
        TOML.print(f, Dict("provenance" => record))
    end
end
