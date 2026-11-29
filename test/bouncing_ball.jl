import DifferentialEquations as DE
using Test

chapter = joinpath(@__DIR__, "..", "Callbacks.qmd")
for slide in split(read(chapter, String), r"^## "m)
    startswith(slide, "Multiple Walls: VectorContinuousCallback\n") || continue
    for cell in eachmatch(r"^```\{julia\}\n(.*?)^```$"ms, slide)
        # Exercise the slide's trajectory without starting a plotting backend.
        code = first(split(cell[1], r"^Plots\.plot\("m; limit = 2))
        include_string(@__MODULE__, code, chapter)
    end
end

@testset "Bouncing ball in a room" begin
    @test DE.successful_retcode(sol)
    @test sol.t[end] == 15.0

    tol = 1e-8
    min_y = minimum(sol[1, :])
    min_x, max_x = extrema(sol[3, :])
    @test min_y >= -tol
    @test min_x >= -tol
    @test max_x <= 10 + tol

    # The solver saves the incoming and outgoing states at the same impact time.
    floor_times = Float64[]
    wall_positions = Float64[]
    for i in 2:length(sol.t)
        sol.t[i] == sol.t[i - 1] || continue
        y, vy, x, vx = sol.u[i]
        incoming = sol.u[i - 1]
        if abs(y) <= tol && incoming[2] < 0 < vy
            push!(floor_times, sol.t[i])
        end
        if (abs(x) <= tol && incoming[4] < 0 < vx) ||
                (abs(x - 10) <= tol && incoming[4] > 0 > vx)
            push!(wall_positions, x)
        end
    end
    println("Minimum y = $min_y, x range = ($min_x, $max_x)")
    println("Floor bounce times = $floor_times, wall bounce positions = $wall_positions")
    @test any(x -> abs(x - 10) <= tol, wall_positions)
    @test any(x -> abs(x) <= tol, wall_positions)
    # Free fall from rest at a height of 50 under gravity 9.8.
    @test !isempty(floor_times) && first(floor_times) ≈ sqrt(2 * 50 / 9.8)
end

@testset "Simultaneous floor and wall impact" begin
    vy, vx = -2.0, 3.0
    corner = (u = [0.0, vy, 10.0, vx],)
    affect!(corner, [-1, 1])
    @test corner.u[2] == -0.9 * vy
    @test corner.u[4] == -0.9 * vx
end
