using LinearSolve: KrylovJL_GMRES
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

include(joinpath(@__DIR__, "..", "brusselator_reference.jl"))

@testset "Preconditioned Brusselator endpoint" begin
    @test size(brusselator_sparse.u0) == (32, 32, 2)
    @test brusselator_sparse.tspan == (0.0, 11.5)

    reference = brusselator_reference(brusselator_sparse, 1.1)
    cells = filter(cell -> !startswith(cell, "#| include: false"), julia_cells(slides, "Preconditioned Krylov"))
    @test length(cells) == 2
    for (index, cell) in enumerate(cells)
        sol = include_string(@__MODULE__, cell, chapter)
        endpoint_error = maximum(abs, sol.u[end] - reference)
        println("Krylov cell $index: $(sol.retcode), t = $(sol.t[end]), max endpoint error = $endpoint_error")
        @test successful_retcode(sol)
        @test sol.t[end] == 11.5
        @test endpoint_error < BRUSSELATOR_ENDPOINT_TOLERANCE
    end
end
