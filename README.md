# JuliaCon 2025: A Deep Dive Into DifferentialEquations.jl

[See the built version of the workshop notes!](https://sciml.github.io/2025-JuliaCon-DifferentialEquations-Workshop/)

[See the video recording of the workshop at JuliaCon 2025!](https://www.youtube.com/watch?v=lSGFAmXKIsE)

## Rendering

Install dependencies with

```julia
import Pkg
Pkg.instantiate()
```

Make sure Quarto is installed correctly with

```julia
using quarto_jll
run(`$(quarto()) check install`)
```

Then, if all is good you can render the presentation locally with

```julia
run(`$(quarto()) render index.qmd`)
```

## Regression checks

Run these commands after instantiating the project.

```sh
julia --project test/pde.jl
julia --project test/gpu.jl
julia --project test/resolve.jl
```

The project resolves with CUDA.jl 5.9 (together with DiffEqGPU.jl 3.18, the last
series that allows CUDA.jl 5) or with CUDA.jl 6.2 and later. CUDA.jl 5.9.7 does not
load on Julia 1.13; use Julia 1.12 or earlier with CUDA.jl 5. The GPU examples
require a working CUDA device. On such a machine, run
`julia --project test/gpu.jl --cuda` to check both ensemble backends, including
the adaptive solves shown in the slides, and the within-problem CUDA example. This
check passes all 56 assertions on a Tesla T4 with CUDA.jl 6 (Julia 1.12.6, CUDA
runtime 13.0). It has not been run on a CUDA device with CUDA.jl 5.
