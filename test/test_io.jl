@testset "IO" begin
    @testset "verify_checksum" begin
        tmpfile = tempname()
        write(tmpfile, "hello world")
        expected = bytes2hex(SHA.sha256("hello world"))
        @test verify_checksum(tmpfile, expected)
        @test !verify_checksum(tmpfile, "0000000000000000")
        rm(tmpfile)
    end

    @testset "write_provenance" begin
        tmpfile = tempname() * ".toml"
        write_provenance(tmpfile;
            doi="10.5061/dryad.c213h",
            url="https://example.com",
            retrieval_date="2026-03-13",
            checksum="abc123"
        )
        @test isfile(tmpfile)
        content = TOML.parsefile(tmpfile)
        @test content["provenance"]["doi"] == "10.5061/dryad.c213h"
        rm(tmpfile)
    end

    @testset "load_foodweb_from_dryad" begin
        # Create synthetic Dryad-format files
        tmpdir = mktempdir()

        # Write a small 5×5 adjacency matrix as .dat
        dat_path = joinpath(tmpdir, "test.dat")
        adj = [0 1 0 0 0; 0 0 1 0 0; 0 0 0 1 1; 0 0 0 0 0; 0 0 0 0 0]
        open(dat_path, "w") do f
            for i in 1:5
                println(f, join(adj[i, :], " "))
            end
        end

        # Write a minimal xlsx with guild info
        xlsx_path = joinpath(tmpdir, "test.xlsx")
        data_cols = [
            [1, 2, 3, 4, 5],
            ["Phytoplankton", "Zooplankton", "Small fish",
             "Large fish", "Apex predator"],
            ["pelagic", "pelagic", "reef", "reef", "reef"],
            [0, 1, 1, 1, 1],
            [".", "1", "2", "3", "3"]
        ]
        col_names = ["Guild Number", "Guild Description",
            "Foraging Habitat", "Number of Prey", "Prey"]
        XLSX.writetable(xlsx_path, data_cols, col_names)

        fw = load_foodweb_from_dryad(xlsx_path, dat_path; site_name="Test")
        @test nspecies(fw) == 5
        @test nlinks(fw) == 4
        @test fw.site_name == "Test"
        @test fw.species_names[1] == "Phytoplankton"
        @test fw.species_names[5] == "Apex predator"
        @test fw.metadata["source"] == "Dryad DOI:10.5061/dryad.c213h"

        rm(tmpdir; recursive=true)
    end

    @testset "load_connectivity_from_matrix" begin
        tmpdir = mktempdir()
        mat_path = joinpath(tmpdir, "weights.dat")
        W = [0.0 0.5 0.2; 0.3 0.0 0.1; 0.0 0.4 0.0]
        open(mat_path, "w") do f
            for i in 1:3
                println(f, join(W[i, :], " "))
            end
        end

        cn = load_connectivity_from_matrix(mat_path;
            unit_ids=["A", "B", "C"])
        @test nunits(cn) == 3
        @test cn.weights[1, 2] ≈ 0.5
        @test cn.unit_ids == ["A", "B", "C"]

        rm(tmpdir; recursive=true)
    end

    @testset "load_connectivity_from_csv" begin
        tmpdir = mktempdir()
        csv_path = joinpath(tmpdir, "connections.csv")
        CSV.write(csv_path, DataFrame(
            source = ["u1", "u1", "u2", "u3"],
            target = ["u2", "u3", "u3", "u1"],
            weight = [0.8, 0.2, 0.5, 0.3]
        ))

        cn = load_connectivity_from_csv(csv_path)
        @test nunits(cn) == 3
        @test cn.weights[
            findfirst(==("u1"), cn.unit_ids),
            findfirst(==("u2"), cn.unit_ids)
        ] ≈ 0.8

        rm(tmpdir; recursive=true)
    end
end
