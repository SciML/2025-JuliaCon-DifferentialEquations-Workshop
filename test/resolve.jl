using Pkg, Test, TOML

project = TOML.parsefile(joinpath(@__DIR__, "..", "Project.toml"))
diffeqgpu_floor = VersionNumber(project["compat"]["DiffEqGPU"])

@testset "CUDA $spec resolves with DiffEqGPU $diffeqgpu_floor" for spec in strip.(split(project["compat"]["CUDA"], ","))
    series = VersionNumber(spec)
    trial = deepcopy(project)
    trial["compat"]["CUDA"] = "~$series"
    trial["compat"]["DiffEqGPU"] = "=$diffeqgpu_floor"
    mktempdir() do dir
        open(io -> TOML.print(io, trial), joinpath(dir, "Project.toml"), "w")
        Pkg.activate(dir)
        withenv("JULIA_PKG_PRECOMPILE_AUTO" => "0") do
            Pkg.instantiate()
        end
        versions = Dict(info.name => info.version for info in values(Pkg.dependencies()))
        @test versions["DiffEqGPU"] == diffeqgpu_floor
        @test (versions["CUDA"].major, versions["CUDA"].minor) == (series.major, series.minor)
    end
end
