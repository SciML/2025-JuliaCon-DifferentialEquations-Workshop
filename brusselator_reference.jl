using LinearSolve: KLUFactorization
using OrdinaryDiffEq: ODEFunction, ODEProblem, Rodas5P, solve, successful_retcode

const BRUSSELATOR_ENDPOINT_TOLERANCE = 1.0e-3

function brusselator_reference(prob, forcing_time)
    endpoint = prob.u0
    t0, tf = prob.tspan

    # Freeze the forcing on each side of its jump and use a direct sparse solver.
    for (start, stop) in ((t0, forcing_time), (forcing_time, tf))
        frozen_rhs! = (du, u, p, t) -> prob.f(du, u, p, start)
        rhs = ODEFunction(frozen_rhs!; jac_prototype = copy(prob.f.jac_prototype))
        segment = ODEProblem(rhs, endpoint, (start, stop), prob.p)
        sol = solve(
            segment, Rodas5P(linsolve = KLUFactorization());
            reltol = 1.0e-11, abstol = 1.0e-13, save_everystep = false,
        )
        successful_retcode(sol) && sol.t[end] == stop ||
            error("Brusselator reference returned $(sol.retcode) at t = $(sol.t[end]), expected t = $stop")
        endpoint = sol.u[end]
    end
    return endpoint
end
