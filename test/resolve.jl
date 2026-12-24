using Pkg, Test, TOML

project = TOML.parsefile(joinpath(@__DIR__, "..", "Project.toml"))

# Each supported CUDA.jl series is checked with explicit DiffEqGPU versions. The
# DiffEqGPU floor (3.18.0) is the oldest release that allows CUDA.jl 5.9 together
# with the SciMLBase 3 line used here; 3.21.6 is the last release before the
# CUDA.jl 6.2 lower bound that still accepts every CUDA.jl 6 release.
pairs = [
    (cuda = v"5.9", diffeqgpu = v"3.18.0"),
    (cuda = v"6.2", diffeqgpu = v"3.18.0"),
    (cuda = v"6.2", diffeqgpu = v"3.21.6"),
]

@testset "compat covers every tested CUDA series" begin
    specs = VersionNumber.(strip.(split(project["compat"]["CUDA"], ",")))
    @test Set(pair.cuda for pair in pairs) == Set(specs)
    diffeqgpu_floor = VersionNumber(project["compat"]["DiffEqGPU"])
    @test minimum(pair.diffeqgpu for pair in pairs) == diffeqgpu_floor
end

@testset "CUDA $(pair.cuda) resolves with DiffEqGPU $(pair.diffeqgpu)" for pair in pairs
    trial = deepcopy(project)
    trial["compat"]["CUDA"] = "~$(pair.cuda)"
    trial["compat"]["DiffEqGPU"] = "=$(pair.diffeqgpu)"
    mktempdir() do dir
        open(io -> TOML.print(io, trial), joinpath(dir, "Project.toml"), "w")
        Pkg.activate(dir)
        withenv("JULIA_PKG_PRECOMPILE_AUTO" => "0") do
            Pkg.instantiate()
        end
        versions = Dict(info.name => info.version for info in values(Pkg.dependencies()))
        @test versions["DiffEqGPU"] == pair.diffeqgpu
        @test (versions["CUDA"].major, versions["CUDA"].minor) == (pair.cuda.major, pair.cuda.minor)
    end
end
