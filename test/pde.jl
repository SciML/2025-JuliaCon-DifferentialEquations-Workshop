using Test
using LinearAlgebra, SparseArrays
using OrdinaryDiffEq, OrdinaryDiffEqSDIRK, LinearSolve
using SciMLBase: successful_retcode

include("lesson_chunks.jl")

load_chunk("PDEs.qmd", "function brusselator_loop")
load_chunk("PDEs.qmd", "function init_brusselator")
load_chunk("PDEs.qmd", "detector = TracerSparsityDetector"; before = "@time solve(")
load_chunk("PDEs.qmd", "function incompletelu"; before = "@time solve(")

@testset "Brusselator lecture solves" begin
    cells = filter(cell -> occursin("KenCarp47", cell), lesson_chunks("PDEs.qmd"))
    @test length(cells) == 2
    for cell in cells
        solution = include_string(Main, cell, "PDEs.qmd")
        @test successful_retcode(solution)
        @test solution.t[end] == brusselator_sparse.tspan[2]
        @test all(isfinite, solution.u[end])
    end
end

@testset "Brusselator independent BDF reference" begin
    alg = KenCarp47(linsolve = KrylovJL(precs = incompletelu), concrete_jac = true)
    solution = solve(brusselator_sparse, alg; reltol = 1.0e-8, abstol = 1.0e-10, tstops = [1.1])
    @test successful_retcode(solution)
    @test solution.t[end] == 11.5

    # SciPy BDF with sparse finite differences, split at t = 1.1 (rtol = 1e-11, atol = 1e-13).
    samples = (
        (1, 1, (3.2733383339, 2.2992532573)),
        (10, 19, (3.2785199913, 2.2990780726)),
        (16, 16, (3.2745908891, 2.2992614514)),
        (32, 32, (3.2720971717, 2.2994499619)),
    )
    peak_error = maximum(abs(solution.u[end][i, j, k] - ref[k]) for (i, j, ref) in samples for k in 1:2)
    @test peak_error < 1.0e-3
    @info "Brusselator reference agreement" peak_error
end

@testset "Krylov preconditioner rebuild" begin
    first_matrix = sparse([4.0 -1.0 0.0; -1.0 4.0 -1.0; 0.0 -1.0 4.0])
    second_matrix = first_matrix + 2I
    rhs = [1.0, 2.0, 3.0]
    built_for = Matrix{Float64}[]
    function build_preconditioner(A, p)
        push!(built_for, Matrix(A))
        return incompletelu(A, p)
    end
    cache = init(LinearProblem(first_matrix, rhs), KrylovJL(precs = build_preconditioner))
    @test norm(first_matrix * solve!(cache).u - rhs, Inf) < 1.0e-12
    cache.A = second_matrix
    @test norm(second_matrix * solve!(cache).u - rhs, Inf) < 1.0e-12
    @test built_for == [Matrix(first_matrix), Matrix(second_matrix)]
end
