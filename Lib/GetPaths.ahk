; Contains functions for getting different types of paths, including all possible paths from file managers.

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

GetClipboardPaths(_dataType) {
    ; If the clipboard contents is text, cuts the path where the file is stored.
    ; If the path is valid, adds to the array and returns true
    global ClipboardPaths
    Sleep 150

    _clip := A_Clipboard
    if ((_dataType != 1) || !_clip)
        return

    try {
        Loop, parse, _clip, `n, `r
        {
            if !(_path := GetResolvedPath(A_LoopField))
                continue

            if IsFile(_path) {
                ; Get location of the resolved file
                if !(_len := InStr(_path, "\",, -1))
                    continue

                _path := SubStr(_path, 1, _len - 1)
            }

            ; Resolve and normalize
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
            
            _path := GetResolvedPath(_path)
            if IsFile(_path) {
                ; Get location of the resolved file
                if !(_len := InStr(_path, "\",, -1))
                    continue

                _path := SubStr(_path, 1, _len - 1)
            }

            if !ValidateDirectory("", _path)
                _path := _workingDir
            if !ValidateDirectory("", _path)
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