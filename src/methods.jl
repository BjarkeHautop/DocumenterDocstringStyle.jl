# Argument and keyword names of the methods a docstring documents. Uses the
# Base internals `method_argnames` and `kwarg_decl`; CI runs on LTS and latest.

# Methods whose signature is exactly the docstring's `sig`. `methods(f, sig)`
# returns every intersecting method, which can include a generic fallback with
# other argument names. Returns `(methods, exact)`; `exact` is `false` when
# nothing matched exactly and the intersecting set is used instead.
function documented_methods(f, sig)
    sig === Union{} && return collect(methods(f)), true
    # Docstrings of methods with optional positional arguments store their
    # signature as `Union{Tuple{a}, Tuple{a, b}, ...}`, one part per
    # generated method; each part is matched separately.
    parts = Base.uniontypes(Base.unwrap_unionall(sig))
    found = [documented_methods_part(f, body, sig) for body in parts]
    all(last, found) || return unique(reduce(vcat, first.(found))), false
    return unique(reduce(vcat, first.(found))), true
end

function documented_methods_part(f, body, sig)
    candidates = try
        collect(methods(f, Base.rewrap_unionall(body, sig)))
    catch
        Method[]
    end
    body isa DataType && body <: Tuple || return candidates, false
    target = Base.rewrap_unionall(Tuple{typeof(f), body.parameters...}, sig)
    exact = filter(m -> m.sig == target, candidates)
    return isempty(exact) ? (candidates, false) : (exact, true)
end

function clean_names(names)
    out = String[]
    for s in names
        name = replace(string(s), "..." => "")
        if !isempty(name) && !startswith(name, '#') && !any(==(name), out)
            push!(out, name)
        end
    end
    return out
end

# Positional and keyword names, and whether they come from an exact match.
function method_args(f, sig)
    ms, exact = documented_methods(f, sig)
    pos = reduce(vcat, (Base.method_argnames(m)[2:end] for m in ms); init = Symbol[])
    kws = reduce(vcat, (Base.kwarg_decl(m) for m in ms); init = Symbol[])
    if f isa Function && startswith(string(nameof(f)), '@')
        filter!(s -> !(s in (:__source__, :__module__)), pos)
    end
    return clean_names(pos), clean_names(kws), exact
end
