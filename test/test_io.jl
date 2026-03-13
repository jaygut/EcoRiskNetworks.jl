@testset "IO" begin
    @testset "verify_checksum" begin
        # Create a temp file and verify its checksum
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
end
