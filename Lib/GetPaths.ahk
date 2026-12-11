GetPaths(ByRef paths, _listerIndex := 0, _allDesktops := false, _activePaneOnly := false, _activeTabOnly := false, _showLockedTabs := false) {
    ; Requests paths from all applications whose window class
    ; is recognized as a known file manager class (in Z-order).

    if _allDesktops {
        ; Display all file managers windows from all virtual desktops
        _detectHiddenWindows := A_DetectHiddenWindows
        DetectHiddenWindows % "On"
    }
    if _listerIndex
        _classes := {}

    ; Get file managers uniq IDs
    WinGet, _winIdList, % "list", % "ahk_group ManagerClasses"
    Loop, % _winIdList {
        _winId := _winIdList%A_Index%
        _processId := GetProcessId(_winId)

        if IsAppElevated(_processId)
            continue

        ; Fix specific problems
        WinGetClass, _winClass, % "ahk_id " _winId
        switch _winClass {
            case "ThunderRT6FormDC":
                ; Exclude XYplorer child windows:
                ; main window have "ThunderRT6Main" owner
                _ownerId := DllCall("GetWindow", "ptr", _winId, "uint", 4)
                WinGetClass, _ownerClass, % "ahk_id " _ownerId

                if (_ownerClass != "ThunderRT6Main")
                    continue

            case "dopus.lister":
                ; Function name without dot .
                _winClass := "Dopus"
        }

        try {
            if _listerIndex {
                ; Skip this lister if it's current Z-order
                ; doesn't matches with the required Z-index
                if _classes.hasKey(_winClass)
                    _classes[_winClass] += 1
                else
                    _classes[_winClass] := 1

                if (_listerIndex != _classes[_winClass])
                    continue
            }

            if !(%_winClass%(_winId, paths, _activePaneOnly, _activeTabOnly, _showLockedTabs))
                AddElevatedName(_processId)

        } catch _ex {
            ; Assume that the file manager is elevated
            if AddElevatedName(_processId)
                continue

            LogException(_ex)
        }
    }

    if _allDesktops
        DetectHiddenWindows % _detectHiddenWindows
}

GetShortPath(ByRef path) {
    /*
    Full path is shortened according to user-specified global parameters
    by shortening directory names to the specified length starting at the beginning
    and separating them with the specified delimiter.
    Additional options may change the final view.
    */
    global ShortenEnd, DirsCount, DirNameLength, ShowDriveLetter, PathSeparator, ShortNameIndicator, ShowFirstSeparator

    try {
        ; Return input path if it's really short
        if (StrLen(path) < 4)
            return path    ; Just drive and slash

        _dirs := StrSplit(path, "\")
        _size := _dirs.length()

        if (_size = 1)
            return path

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
    return path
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

GetClipboardPaths(_dataType) {
    ; If the clipboard contents is text, cuts the path where the file is stored.
    ; If the path is valid, adds to the array and returns true
    global ClipboardPaths
    Sleep 150

    _clip := A_Clipboard
    if ((_dataType != 1) || !_clip)
        return

    try {
        Loop, parse, _clip, `n
        {
            if !(_path := A_LoopField)
                continue
            
            ; Resolve and normalize
            if ValidateDirectory("", _path) {
                ClipboardPaths.push([_path, "Clipboard"])
                continue
            }

            if !IsFile(_path)
                continue
            
            ; Get location of the resolved file
            if !(_len := InStr(_path, "\",, -1))
                continue

            _path := SubStr(_path, 1, _len - 1)
            if ValidateDirectory("", _path)
                ClipboardPaths.push([_path, "Clipboard"])
        }
    } catch _ex {
        LogException(_ex)
    }

    ; Force menu update
    DeleteMenu()
}

GetFavoritePaths(ByRef paths, ByRef favoritesDir) {
    ; Analyzes shortcuts from FavoritesDir and adds the target path / working directory to the array along with metadata.
    ; Returns the number of added paths.
    _count := 0

    static time := ""
    _time := ""
    try {
        FileGetTime, _time, % favoritesDir, M
        if (_time != "" && _time = time)
            return 0
    }
    time  := _time
    paths := []

    Loop, files, % favoritesDir "\*.lnk", R
	{
        try {
            FileGetShortcut, % A_LoopFileFullPath, _path, _workingDir,, _title, _icon, _iconNumber

            if (!_path || !ValidateDirectory("", _path))
                _path := _workingDir

            if (!_path || !ValidateDirectory("", _path))
                continue

            if _icon
                _icon := ExpandVariables(_icon)
            else
                _icon := "Favorite"

            if (_title := Trim(_title, " `t")) {
                _title := ExpandVariables(_title)
                paths.push([_path, _icon, _iconNumber, _title])
            } else {
                paths.push([_path, _icon, _iconNumber])
            }
            _count++
        } catch _ex {
            LogException(_ex)
        }
	}
    return _count
}

ReadPinnedPaths(ByRef paths) {
    _paths := ReadValue("PinnedPaths", "App", A_Space)
    if _paths {
        loop, parse, _paths, `|
        {
            paths.push([A_LoopField, "Pin"])
        }
    }

    return paths.length()
}

WritePinnedPaths(ByRef paths) {
    _length := paths.length()
    _paths  := ""

    if _length {
        for _, _arr in GetUniqPaths(paths)
            _paths .= "|" . _arr[1]

        _paths := LTrim(_paths, "|")
    }

    WriteValue("PinnedPaths", _paths, "App")
    return _length
}