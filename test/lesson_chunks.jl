const LESSON_DIR = get(ENV, "WORKSHOP_LESSON_DIR", joinpath(@__DIR__, ".."))

function lesson_chunks(file)
    path = joinpath(LESSON_DIR, file)
    return [cell.captures[1] for cell in eachmatch(r"```\{julia\}\n(.*?)\n```"s, read(path, String))]
end

function load_chunk(file, marker; before = nothing)
    code = only(filter(cell -> occursin(marker, cell), lesson_chunks(file)))
    if before !== nothing
        code = first(split(code, before; limit = 2))
    end
    return include_string(Main, code, joinpath(LESSON_DIR, file))
end
