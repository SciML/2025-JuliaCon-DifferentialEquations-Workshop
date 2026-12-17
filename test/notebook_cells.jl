# Runs lesson cells as written and checks their results against closed-form
# solutions or SciPy references (DOP853, Radau and BDF at rtol <= 1e-11).
using Test

function cells(file, marker)
    source = read(joinpath(@__DIR__, "..", file), String)
    blocks = [m[1] for m in eachmatch(r"^```\{julia\}\n(.*?)^```"ms, source)]
    return filter(contains(marker), blocks)
end
run_cell(mod, file, marker) = include_string(mod, only(cells(file, marker)), file)
value(mod, name) = Base.invokelatest(getglobal, mod, name)
succeeded(sol) = Symbol(sol.retcode) === :Success

@testset "Notebook cells" begin
    @testset "mass-matrix DAE" begin
        mod = Module()
        include_string(mod, "import DifferentialEquations as DE; import Plots")
        run_cell(mod, "Introduction.qmd", "mass_matrix = M")
        sol = value(mod, :sol)
        reference = [0.01786592114228, 7.274751468511e-8, 0.982134006110205]
        @test succeeded(sol)
        @test sol.t[end] == 1.0e5
        @test maximum(abs, sol.u[end] - reference) < 1.0e-7
        @test isapprox(sol.u[end][2], reference[2]; rtol = 1.0e-4)
        @test maximum(u -> abs(sum(u) - 1), sol.u) < 1.0e-8
    end

    @testset "preset-time doses" begin
        mod = Module()
        run_cell(mod, "Callbacks.qmd", "import DifferentialEquations as DE")
        run_cell(mod, "Callbacks.qmd", "PresetTimeCallback(dosetimes")
        sol = value(mod, :sol)
        exact = ((10exp(-4) + 10) * exp(-4) + 10) * exp(-2)
        @test succeeded(sol)
        @test isapprox(sol.u[end][1], exact; rtol = 1.0e-3)
    end

    pde = Module()
    run_cell(pde, "PDEs.qmd", "const N = 32")
    run_cell(pde, "PDEs.qmd", "function init_brusselator")
    run_cell(pde, "PDEs.qmd", "TracerSparsityDetector()")
    include_string(pde, "import DifferentialEquations as DE; using LinearSolve")

    preconditioned = cells("PDEs.qmd", "KenCarp47")
    @test length(preconditioned) == 2
    @testset "preconditioned Brusselator $i" for (i, code) in enumerate(preconditioned)
        sol = include_string(pde, code, "PDEs.qmd")
        # (i, j) => (u, v) at t = 11.5
        reference = (
            (1, 1) => (3.2733383339, 2.2992532573),
            (10, 19) => (3.2785199913, 2.2990780726),
            (16, 16) => (3.2745908891, 2.2992614514),
            (32, 32) => (3.2720971717, 2.2994499619),
        )
        @test succeeded(sol)
        @test sol.t[end] == 11.5
        error = maximum(abs(sol.u[end][i, j, k] - uv[k]) for ((i, j), uv) in reference, k in 1:2)
        @test error < 1.0e-3
    end

    split_cells = cells("PDEs.qmd", "SplitODEProblem(f1, f2")
    @test length(split_cells) == 2
    @testset "split ODE $i" for (i, code) in enumerate(split_cells)
        include_string(pde, code, "PDEs.qmd")
        sol = value(pde, :sol)
        @test succeeded(sol)
        @test isapprox(sol.u[end], sol.prob.u0 * exp(4); rtol = 3.0e-3)
    end

    @testset "Magnus midpoint" begin
        coarse = run_cell(pde, "PDEs.qmd", "function update_func")
        fine = map((8, 16)) do n
            include_string(pde, "solve(magnus_prob, MagnusMidpoint(), dt = 1 / $n)")
        end
        sols = (coarse, fine...)
        reference = [-2.1594376329188, 1.786628309524794]
        errors = [maximum(abs, sol.u[end] - reference) for sol in sols]
        @test all(succeeded, sols)
        @test all(sol -> sol.t[end] == 5.0, sols)
        @test errors[end] < 2.0e-4
        orders = log2.(errors[1:(end - 1)] ./ errors[2:end])
        @test all(order -> 1.8 < order < 2.2, orders)
    end
end
