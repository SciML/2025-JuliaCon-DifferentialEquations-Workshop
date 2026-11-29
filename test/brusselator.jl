using LinearSolve: KLUFactorization
using OrdinaryDiffEq: Rodas5P, successful_retcode
using Test

function julia_cells(slides, title)
    slide = only(filter(section -> startswith(section, title * "\n"), slides))
    return [cell[1] for cell in eachmatch(r"^```\{julia\}\n(.*?)^```$"ms, slide)]
end

chapter = joinpath(@__DIR__, "..", "PDEs.qmd")
slides = split(read(chapter, String), r"^## "m)
for title in ("Brusselator in Julia", "Brusselator in Julia (cont)", "Sparse Jacobian")
    for cell in julia_cells(slides, title)
        include_string(@__MODULE__, cell, chapter)
    end
end

# The Krylov slide also relies on the preceding linear solver slide for this import.
using LinearSolve: KrylovJL_GMRES

@testset "Preconditioned Brusselator endpoint" begin
    @test size(brusselator_sparse.u0) == (32, 32, 2)
    @test brusselator_sparse.tspan == (0.0, 11.5)

    # Integrate each side of the forcing jump with a separate stiff method and
    # a direct sparse linear solver, using the same clamped spatial stencil.
    reference = brusselator_sparse.u0
    for (start, stop) in ((0.0, 1.1), (1.1, 11.5))
        frozen_rhs! = (du, u, p, t) -> brusselator_loop(du, u, p, start)
        rhs = ODEFunction(frozen_rhs!; jac_prototype = float.(jac_sparsity))
        prob = ODEProblem(rhs, reference, (start, stop), p)
        sol = solve(
            prob, Rodas5P(linsolve = KLUFactorization());
            reltol = 1.0e-11, abstol = 1.0e-13, save_everystep = false,
        )
        @test successful_retcode(sol)
        @test sol.t[end] == stop
        reference = sol.u[end]
    end

    cells = julia_cells(slides, "Preconditioned Krylov")
    @test length(cells) == 2
    for (index, cell) in enumerate(cells)
        sol = include_string(@__MODULE__, cell, chapter)
        endpoint_error = maximum(abs, sol.u[end] - reference)
        println("Krylov cell $index: $(sol.retcode), t = $(sol.t[end]), max endpoint error = $endpoint_error")
        @test successful_retcode(sol)
        @test sol.t[end] == 11.5
        @test endpoint_error < 1.0e-3
    end
end
