using Test
using CUDA, DiffEqGPU, KernelAbstractions, LinearAlgebra, OrdinaryDiffEq
using SciMLBase: successful_retcode

include("lesson_chunks.jl")

backend = if ARGS == ["--cuda"]
    @assert CUDA.functional() "The CUDA tests require a working CUDA device."
    CUDA.CUDABackend()
else
    @assert isempty(ARGS) "Usage: julia --project test/gpu.jl [--cuda]"
    CPU()
end

function short_ensemble(ensemble)
    short_prob = remake(ensemble.prob; tspan = (0.0f0, 0.25f0))
    return EnsembleProblem(short_prob; ensemble.prob_func, safetycopy = false)
end

examples = map(
    (
        ("function lorenz(", Tsit5(), EnsembleGPUArray(backend, 0.0)),
        ("function lorenz2(", GPUTsit5(), EnsembleGPUKernel(backend, 0.0)),
    )
) do (marker, solver, ensemble_alg)
    first = short_ensemble(load_chunk("GPUs.qmd", marker; before = "@time solve("))
    rand(100)
    second = short_ensemble(load_chunk("GPUs.qmd", marker; before = "@time solve("))
    return (; solver, ensemble_alg, first, second)
end

@testset "Ensemble GPU algorithms on $(typeof(backend))" begin
    for (; solver, ensemble_alg, first, second) in examples
        @testset "$(typeof(ensemble_alg))" begin
            options = (; trajectories = 4, adaptive = false, dt = 0.001f0, saveat = 0.125f0)
            first_run = solve(first, solver, ensemble_alg; options...)
            second_run = solve(second, solver, ensemble_alg; options...)

            @test length(first_run.u) == length(second_run.u) == options.trajectories
            samples = [trajectory.prob.p for trajectory in first_run.u]
            @test samples == [trajectory.prob.p for trajectory in second_run.u]
            @test length(unique(samples)) == options.trajectories
            peak_error = 0.0
            for (trajectory, sample) in zip(first_run.u, samples)
                @test successful_retcode(trajectory)
                @test trajectory.t == [0.0f0, 0.125f0, 0.25f0]
                @test all(state -> all(isfinite, state), trajectory.u)
                template = first.prob
                reference_prob = remake(template; u0 = Float64.(template.u0), p = Float64.(sample), tspan = (0.0, 0.25))
                reference = solve(reference_prob, Tsit5(); abstol = 1.0e-12, reltol = 1.0e-12, saveat = 0.125)
                @test successful_retcode(reference)
                peak_error = max(peak_error, maximum(norm.(trajectory.u .- reference.u, Inf)))
            end
            @test peak_error < 5.0e-5
            @info "Ensemble reference agreement" algorithm = typeof(ensemble_alg) peak_error
        end
    end
end

if ARGS == ["--cuda"]
    @testset "Displayed adaptive ensemble solves" begin
        cells = filter(cell -> occursin("@time solve(monteprob", cell), lesson_chunks("GPUs.qmd"))
        @test length(cells) == 4
        for cell in cells
            solution = include_string(Main, cell, "GPUs.qmd")
            @test length(solution.u) == 10_000
            @test all(successful_retcode, solution.u)
            @test all(trajectory -> trajectory.t[end] == trajectory.prob.tspan[2], solution.u)
        end
    end

    load_chunk("GPUs.qmd", "function linear_ode"; before = "\nA = CUDA.randn")
    @testset "Within-problem CUDA solve" begin
        A = Float32[-0.7 0.2; 0.3 -0.4]
        u0 = Float32[1.0, 0.5]
        prob = ODEProblem(linear_ode, CuArray(u0), (0.0f0, 0.25f0), CuArray(A))
        sol = solve(prob, Tsit5(); abstol = 1.0f-7, reltol = 1.0f-7)
        @test successful_retcode(sol)
        @test sol.t[end] == prob.tspan[2]
        @test norm(Array(sol.u[end]) - exp(0.25 * Float64.(A)) * u0, Inf) < 2.0e-6
    end
end
