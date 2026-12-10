IsStr(_haystack, _needle, _pos := 1) {
    return SubStr(_haystack, _pos, StrLen(_needle)) = _needle
}

SliceToStr(_haystack, _needle, _pos := 1) {
    return SubStr(_haystack, _pos, InStr(_haystack, _needle,, -1))
}
