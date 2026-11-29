import CUDA
using OrdinaryDiffEq: ReturnCode
using Test

function cpu_source(cell)
    # Keep the slide's ODE, time span, solver and prob_func. Run a small ensemble
    # with the same DiffEqGPU algorithm on KernelAbstractions' CPU backend.
    return replace(cell,
        "CUDA.randn(" => "randn(",
        "CUDA.rand(" => "rand(",
        "CUDA.CUDABackend()" => "DiffEqGPU.KernelAbstractions.CPU()",
        "trajectories = 10_000" => "trajectories = 4")
end

function slide_solutions(slide, chapter, cuda)
    scope = Module(gensym(:GPUExample))
    solutions = []
    # Capture each top-level solve, including the warmup in a timed example.
    function record_solve(expr)
        # Julia wraps statements ending in a semicolon in a toplevel expression.
        if Meta.isexpr(expr, :toplevel)
            return Expr(:toplevel, map(record_solve, expr.args)...)
        end
        timed = Meta.isexpr(expr, :macrocall) && expr.args[1] == Symbol("@time")
        call = timed ? expr.args[end] : expr
        if Meta.isexpr(call, :call) && call.args[1] == :solve
            return :(push!($solutions, $expr))
        end
        return expr
    end
    for cell in eachmatch(r"^```\{julia\}\n(.*?)^```$"ms, slide)
        source = cuda ? cell[1] : cpu_source(cell[1])
        include_string(record_solve, scope, source, chapter)
    end
    return solutions
end

chapter = joinpath(@__DIR__, "..", "GPUs.qmd")
slides = split(read(chapter, String), r"^## "m)
cuda = CUDA.functional()
println(cuda ? "CUDA available: running the slide workloads" : "CUDA not available: CPU fallback")
ensemble_count = cuda ? 10_000 : 4
examples = (("Within GPU example", 10.0f0, 1),
    ("EnsembleGPUArray", 100.0f0, 2), ("EnsembleGPUKernel Continued", 10.0f0, 2))

@testset "GPU examples" begin
    @testset "$title" for (title, final_time, calls) in examples
        slide = only(filter(s -> startswith(s, title * "\n"), slides))
        solutions = slide_solutions(slide, chapter, cuda)
        @test length(solutions) == calls
        for (i, solution) in enumerate(solutions)
            matrix_ode = calls == 1
            trajectories = matrix_ode ? (solution,) : solution.u
            @test length(trajectories) == (matrix_ode ? 1 : ensemble_count)
            retcodes = unique(sol.retcode for sol in trajectories)
            final_times = extrema(sol.t[end] for sol in trajectories)
            @test retcodes == [ReturnCode.Success]
            @test final_times == (final_time, final_time)
            label = matrix_ode ? title : "$title " * ("warmup", "timed")[i]
            println("$label: trajectories=$(length(trajectories)) ",
                "retcodes=$(join(retcodes, ", ")) final_times=$final_times")
        end
    end
end
