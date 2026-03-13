"""
Data loading, parsing, and provenance tracking.
"""

"""
    load_foodweb_from_dryad(xlsx_path, dat_path; site_name="", guild_key_path=nothing)

Load a food web from Dryad dataset files (Roopnarine & Hertog, 2012).

The xlsx file contains guild descriptions with columns:
Guild Number, Guild Description, Foraging Habitat, Number of Prey, Prey.

The dat file contains a space-delimited 265×265 binary adjacency matrix
where entry [i,j]=1 means guild i is consumed by guild j.

# Arguments
- `xlsx_path` — path to per-site Excel file (items 1-3)
- `dat_path` — path to .dat file with binary adjacency matrix (items 5-7)
- `site_name` — name of the site (e.g., "Cayman", "Cuba", "Jamaica")
- `guild_key_path` — optional path to master guild key xlsx (item 4)

Returns a `FoodWeb`.
"""
function load_foodweb_from_dryad(
    xlsx_path::AbstractString,
    dat_path::AbstractString;
    site_name::String = "",
    guild_key_path::Union{Nothing,AbstractString} = nothing
)
    # Read adjacency matrix
    adj = readdlm(dat_path, Int)
    n = size(adj, 1)
    @assert size(adj, 2) == n "Adjacency matrix must be square, got $(size(adj))"

    # Read guild descriptions from xlsx
    xf = XLSX.readxlsx(xlsx_path)
    sheet_name = XLSX.sheetnames(xf)[1]
    dims = XLSX.get_dimension(xf[sheet_name])
    data = XLSX.readdata(xlsx_path, sheet_name * "!" * string(dims))

    # Build guild name mapping (guild_number => description)
    guild_names = Dict{Int,String}()
    for r in 2:size(data, 1)
        gnum = data[r, 1]
        gdesc = data[r, 2]
        if gnum isa Number && gdesc isa AbstractString
            guild_names[Int(gnum)] = strip(string(gdesc))
        elseif gnum isa Number && !haskey(guild_names, Int(gnum))
            guild_names[Int(gnum)] = "Guild $(Int(gnum))"
        end
    end

    # Create species names array (indexed 1:n)
    species_names = [get(guild_names, i, "Guild $i") for i in 1:n]

    # Build metadata
    metadata = Dict{String,Any}(
        "source" => "Dryad DOI:10.5061/dryad.c213h",
        "xlsx_file" => basename(xlsx_path),
        "dat_file" => basename(dat_path),
        "n_guilds_total" => n,
        "n_guilds_described" => length(guild_names),
        "n_links" => sum(adj)
    )

    # Add guild key info if provided
    if guild_key_path !== nothing
        metadata["guild_key_file"] = basename(guild_key_path)
    end

    return FoodWeb(adj, species_names; site_name=site_name, metadata=metadata)
end

"""
    load_connectivity_from_csv(csv_path; id_col=1, source_col=2, target_col=3, weight_col=4)

Load a connectivity network from a CSV file with columns for
source unit, target unit, and connection weight.

Returns a `ConnectivityNetwork`.
"""
function load_connectivity_from_csv(
    csv_path::AbstractString;
    id_col::Union{Int,Symbol} = :auto,
    source_col::Union{Int,Symbol} = :auto,
    target_col::Union{Int,Symbol} = :auto,
    weight_col::Union{Int,Symbol} = :auto
)
    df = CSV.read(csv_path, DataFrame)

    # Auto-detect columns
    cols = names(df)
    if source_col == :auto
        source_col = _find_col(cols, ["source", "from", "src", "origin"])
    end
    if target_col == :auto
        target_col = _find_col(cols, ["target", "to", "dst", "dest", "destination"])
    end
    if weight_col == :auto
        weight_col = _find_col(cols, ["weight", "prob", "probability", "strength", "connection"])
    end

    src_name = cols[source_col isa Int ? source_col : findfirst(==(string(source_col)), cols)]
    tgt_name = cols[target_col isa Int ? target_col : findfirst(==(string(target_col)), cols)]
    wt_name = cols[weight_col isa Int ? weight_col : findfirst(==(string(weight_col)), cols)]

    # Get unique unit IDs
    all_ids = sort(unique(vcat(string.(df[!, src_name]), string.(df[!, tgt_name]))))
    n = length(all_ids)
    id_to_idx = Dict(id => i for (i, id) in enumerate(all_ids))

    # Build weight matrix
    W = zeros(n, n)
    for row in eachrow(df)
        i = id_to_idx[string(row[src_name])]
        j = id_to_idx[string(row[tgt_name])]
        W[i, j] = Float64(row[wt_name])
    end

    metadata = Dict{String,Any}(
        "source_file" => basename(csv_path),
        "n_edges" => nrow(df)
    )

    return ConnectivityNetwork(
        W, String.(all_ids);
        coordinates = zeros(n, 2),
        metadata = metadata
    )
end

function _find_col(cols, candidates)
    for c in candidates
        idx = findfirst(x -> lowercase(x) == c, cols)
        idx !== nothing && return idx
    end
    # Try substring match
    for c in candidates
        idx = findfirst(x -> occursin(c, lowercase(x)), cols)
        idx !== nothing && return idx
    end
    return 1  # fallback
end

"""
    load_connectivity_from_tnc(zip_path)

Load the TNC Caribbean reef connectivity network from a ZIP archive.
Extracts CSV data from the ZIP and builds a `ConnectivityNetwork`.

Returns a `ConnectivityNetwork` with 423 reef units.
"""
function load_connectivity_from_tnc(zip_path::AbstractString)
    # Extract ZIP to temp directory and find CSV files
    tmpdir = mktempdir()
    try
        run(`unzip -q $zip_path -d $tmpdir`)
        # Find CSV files
        csv_files = String[]
        for (root, dirs, files) in walkdir(tmpdir)
            for f in files
                if endswith(lowercase(f), ".csv")
                    push!(csv_files, joinpath(root, f))
                end
            end
        end
        isempty(csv_files) && error("No CSV files found in ZIP archive")
        return load_connectivity_from_csv(csv_files[1])
    finally
        rm(tmpdir; recursive=true, force=true)
    end
end

"""
    load_connectivity_from_matrix(matrix_path; unit_ids=nothing, delimiter=' ')

Load a connectivity network from a weight matrix file.
"""
function load_connectivity_from_matrix(
    matrix_path::AbstractString;
    unit_ids::Union{Nothing,Vector{String}} = nothing,
    delimiter::Char = ' '
)
    W = readdlm(matrix_path, delimiter, Float64)
    n = size(W, 1)
    @assert size(W, 2) == n "Weight matrix must be square"

    ids = unit_ids === nothing ? ["unit_$i" for i in 1:n] : unit_ids
    @assert length(ids) == n "Unit IDs must match matrix dimensions"

    return ConnectivityNetwork(
        W, ids;
        metadata = Dict{String,Any}("source_file" => basename(matrix_path))
    )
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
