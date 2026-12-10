@testsnippet JsonParity begin
    function _json_approx_equal(
            a,
            b;
            rtol::Float64 = 1.0e-5,
            atol::Float64 = 1.0e-6,
            exact_ints::Bool = false,
        )::Bool
        if a isa AbstractDict && b isa AbstractDict
            Set(string.(keys(a))) == Set(string.(keys(b))) || return false
            return all(
                k -> _json_approx_equal(
                    a[k], b[string(k)]; rtol = rtol, atol = atol, exact_ints = exact_ints
                ),
                keys(a),
            )
        elseif a isa AbstractVector && b isa AbstractVector
            length(a) == length(b) || return false
            return all(
                i -> _json_approx_equal(
                    a[i], b[i]; rtol = rtol, atol = atol, exact_ints = exact_ints
                ),
                eachindex(a),
            )
        elseif a isa Bool || b isa Bool
            return a === b
        elseif exact_ints && a isa Integer && b isa Integer
            return a == b
        elseif a isa Real && b isa Real
            return isapprox(Float64(a), Float64(b); rtol = rtol, atol = atol)
        end
        return a == b
    end
end
