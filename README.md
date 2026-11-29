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
```

On a machine with a working CUDA device, run `julia --project test/gpu.jl --cuda`
to check both ensemble backends on the device and the within-problem CUDA example.
