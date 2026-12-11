; Basic path operations.

IsPath(_path) {
    ; https://learn.microsoft.com/en-us/windows/win32/api/shlwapi/nf-shlwapi-pathfileexistsw
    static shlwapi := DllCall("GetModuleHandle", "str", "Shlwapi", "ptr")
    static IsFile  := DllCall("GetProcAddress", "ptr", shlwapi, "astr", "PathFileExistsW", "ptr")

    return DllCall(IsFile, "str", _path)
}

IsFile(_path) {
    static INVALID_FILE_ATTRIBUTES := 0xFFFFFFFF
    static FILE_ATTRIBUTE_DIRECTORY := 0x00000010

    _attr := DllCall("GetFileAttributesW", "Str", _path, "UInt")

    return (_attr != INVALID_FILE_ATTRIBUTES)
       && !(_attr & FILE_ATTRIBUTE_DIRECTORY)
}

ExpandVariables(_path) {
    ; Performs a dereference of all built-in, declared and env. variables
    ; Returns the number of expanded variables.
    _pos := 0
    while (_pos := RegExMatch(_path, "%(\w+)%", _var, ++_pos)) {
        if IsSet(%_var1%) {
            _path := StrReplace(_path, "%" _var1 "%", %_var1%)
        } else {
            EnvGet, _env, % _var1
            _path := StrReplace(_path, "%" _var1 "%", _env)
        }
    }
    return _path
}

GetFullPath(_path) {
    ; Resolves relative path to full (absolute) path.
    _len := DllCall("GetFullPathNameW", "Str", _path, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !_len
        return _path
    
    VarSetCapacity(_fullPath, _len * 2, 0)
    _fullPathLen := DllCall("GetFullPathNameW", "Str", _path, "UInt", _len, "Ptr", &_fullPath, "Ptr", 0, "UInt")
    if !_fullPathLen
        return _path
    
    return StrGet(&_fullPath, _fullPathLen)
}

GetShortPath(_path) {
    /*
    Full path is shortened according to user-specified global parameters
    by shortening directory names to the specified length starting at the beginning
    and separating them with the specified delimiter.
    Additional options may change the final view.
    */
    global ShortenEnd, DirsCount, DirNameLength, ShowDriveLetter, PathSeparator, ShortNameIndicator, ShowFirstSeparator

    try {
        ; Return input path if it's really short
        if (StrLen(_path) < 4)
            return _path    ; Just drive and slash

        _dirs := StrSplit(_path, "\")
        _size := _dirs.length()

        if (_size = 1)
            return _path

        ; Variable to return
        _shortPath := ShowDriveLetter ? _dirs[1] : ""

        ; Parse the _dirs array, omit drive letter
        if ShortenEnd {
            _index := 2
            _stop  := Min(DirsCount + 1, _size)
        } else {
            _index := Max(2, _size - DirsCount + 1)
            _stop  := _size

            ; An indication that there are more paths after the drive letter
            if ShowFirstSeparator
                _shortPath .= ShortNameIndicator
        }

        ; Add first separator if needed
        if (ShowFirstSeparator || ShowDriveLetter)
            _shortPath .= PathSeparator

        loop, % _size {
            _dir := _dirs[_index]
            _length  := StrLen(_dir)
            _dirName := SubStr(_dir, 1, Min(_length, DirNameLength))

            _shortPath .= _dirName
            if (_length > DirNameLength)
                _shortPath .= ShortNameIndicator

            if (_index = _stop)
                break

            _shortPath .= PathSeparator
            _index++
        }

        ; The shortened path fits into DirsCount
        ; but there are still directories remaining
        if ((_index != _size) && (_length <= DirNameLength))
            _shortPath .= ShortNameIndicator

        return _shortPath

    } catch _ex {
        LogException(_ex)
    }
    return _path
}

GetUniqPaths(paths) {
    _seen := {}
    _paths := []
    for _, _arr in paths {
        _path := _arr[1]
        if !_seen.hasKey(_path) {
            _paths.push(_arr)
            _seen[_path] := true
        }
    }
    return _paths
}

ValidateDirectory(_paramName, ByRef path, _associatedParamName := "", ByRef associatedParam := false) {
    /*
    Resolves variables in path, filters it, checks if its exists.
    If not, sets `associatedParam` value to 0.
    Returns 2-line string which depends on path existence:
   "paramName=path or config value
    associatedParamName=it's value"

    Returns an empty string if `paramName` is empty and path doesn't exist.
    */

    ; https://learn.microsoft.com/en-us/windows/win32/api/shlwapi/nf-shlwapi-pathisdirectoryw
    static shlwapi := DllCall("GetModuleHandle", "str", "Shlwapi", "ptr")
    static IsDir   := DllCall("GetProcAddress", "Ptr", shlwapi, "astr", "PathIsDirectoryW", "ptr")

    path := Trim(path, " `t'""")
    path := ExpandVariables(path)

    ; Preserve leading UNC separator.
    if !IsStr(path, "\\", 1) {
        ; Preserve special paths
        path := GetFullPath(path)
        path := Trim(path, "\/.")
    }

    if DllCall(IsDir, "str", path) {
        if _associatedParamName
           _associatedParamName .= "=" associatedParam "`n"

        return _paramName "=" path "`n" _associatedParamName
    }

    if !_paramName
        return ""

    ; If path is empty, assume it's intentional and skip this block
    _default := ""
    if (path) {
        try {
            _default := ReadValue(_paramName)
            if (associatedParam) {
                LogError("Directory not found: '" path "'", _paramName, "Specify the full path to the directory")
            }
        }
    }

    if (_default && DllCall(IsDir, "str", _default)) {
        path := _default
    } else {
        associatedParam := false
    }

    if _associatedParamName
       _associatedParamName .= "=" associatedParam "`n"

    return _paramName "=" path "`n" _associatedParamName
}

ValidateFile(_filePath) {
    ; Collects debugging information about the file and attempts to read it.
    _extra := "Cant write data to the file"

    if !_filePath {
        _extra := "File path is empty"
    } else if !IsFile(_filePath) {
        _extra := "Unable to create file"
    } else {
        _file := FileOpen(_filePath, "r")

        if !IsObject(_file) {
            FileGetAttrib, _attr, % _filePath
            _extra := "Unable to get access to the file"
        } else {
            _extra     := "`nReading existing file`n"

            _firstLine := RTrim(_file.readLine(), " `r`n")
            _extra     .= Format("Encoding: {} First line: {}, Size in bytes: {} HWND: {}`n"
                                 , _file.encoding, _firstLine, _file.length, _file.handle)
        }
        _file.Close()

        try {
            FileGetAttrib, _attr, % _filePath
            _extra .= "File attributes: " _attr
        }
    }

    return "'" _filePath "' - " _extra "`n"
}