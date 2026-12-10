/*
Contains tabs getters for different cases. All functions are called from Lib\TotalCommander.ahk
All functions add options to the array by reference and return the number of added paths.
See options and documentation in Lib\MenuFrontend.ahk
*/

WaitForTabs(ByRef tabsDir, ByRef tabsFile, _attempts := 3) {
    ; Waits for access to a file with tabs.
    ; Monitors write changes for a dynamic fast timeout instead of Sleep().

    _notificationId := DllCall("FindFirstChangeNotificationW", "ptr", &tabsDir, "int", 1, "uint", 17)
    if (_notificationId = -1)
       throw Exception("Tabs directory doesn't exist"
                     , "TotalCmd tabs"
                     , "Please create it manually: '" tabsDir "'")
    
    _code := 0
    loop % _attempts {
        ; Wait for the write changes with timeout
        _result := DllCall("WaitForSingleObject", "ptr", _notificationId, "uint", 500)
        DllCall("FindNextChangeNotification", "ptr", _notificationId)

        if (_result != 0)
            continue

        ; Request access to the file
        ; Wait in case the tabs is writed again
        Sleep 50
        _fileId := DllCall("CreateFileW"
            , "ptr", &tabsFile
            , "uint", 0x80000000          ; Read access
            , "uint", 0, "uint", 0
            , "uint", 3                   ; Open only if exists
            , "uint", 0, "uint", 0)
        
        _code := A_LastError
        if (_fileId = -1) {
            ; File is being used
            Sleep 50
            continue
        }

        DllCall("CloseHandle", "ptr", _fileId)
        DllCall("FindCloseChangeNotification", "ptr", _notificationId)
        return true
    }

    DllCall("FindCloseChangeNotification", "ptr", _notificationId)

    throw Exception("Unable to access tabs"
        , "TotalCmd tabs"
        , _code ? GetErrorMessage(_code) : "")
}

ParseTotalTabs(ByRef tabsFile, ByRef paths, _activePaneOnly := false, _activeTabOnly := false, _showLockedTabs := false) {
    /*
    Parses tabsFile:
    - "activetab" key contains active tab index (zero-based).
    - "activetabs" section contains tabs from active pane.
    - "inactivetabs" section contains tabs from other pane.
    Returns number of added paths.

    The file uses the system ANSI code page. A string with characters
    outside that code page is saved as UTF-8 with its own BOM (EF BB BF),
    so decoding is decided per byte, not per file.
    https://www.ghisler.ch/board/viewtopic.php?p=493584#p493552
    */
    _activeIdx := 0
    _paths := []

    if !(_f := FileOpen(tabsFile, "r"))
        return 0

    _size := _f.Length
    VarSetCapacity(_bytes, _size + 1, 0)
    _f.RawRead(_bytes, _size)
    _f.Close()

    _pos := 0
    while (_pos < _size) {
        ; Line is [_lineStart, _lineEnd), without trailing CR
        _lineStart := _pos
        _lineEnd := FindChar(_bytes, "`n", _pos, _size)
        if (_lineEnd < 0)
            _lineEnd := _size

        _pos := _lineEnd + 1
        ; Every `continue` below moves to the next line
        if (_lineEnd > _lineStart && IsChar(_bytes, "`r", _lineEnd - 1))
            _lineEnd--
        if (_lineEnd <= _lineStart)
            continue

        ; "[inactivetabs]" section ends the active pane
        if IsChar(_bytes, "[", _lineStart) {
            if (_activePaneOnly && IsChar(_bytes, "i", _lineStart + 1))
                break

            continue
        }

        ; Each line contains key=value pairs
        _eq := FindChar(_bytes, "=", _lineStart, _lineEnd)
        if (_eq < 0)
            continue

        _key := Chr(NumGet(_bytes, _eq - 1, "UChar"))  ; last char of the key
        _valStart := _eq + 1

        if (_key = "h") {
            ; path
            _path := ParseString(_bytes, _valStart, _lineEnd)
            _paths.push([_path, "TotalCmd"])
        } else if (_key = "b" && !_activeIdx) {
            ; activetab
            _activeIdx := 1 + ParseUInt(_bytes, _valStart, _lineEnd)
        } else if (_key = "s" && !_showLockedTabs) {
            ; options look like 1|0|0|...
            ; the 11th character is the lock flag
            if IsChar(_bytes, "0", _valStart + 10)
                continue

            ; The previous path is locked
            if _activeTabOnly
                _paths[_paths.length()] := []  ; mark as removed
            else
                _paths.pop()

            ; If a path left of `_activeIdx` was removed, shift `_activeIdx`
            if (_paths.length() < _activeIdx)
                _activeIdx--
        }
    }

    ; Push the active path first
    _count := _paths.length()
    if (_paths.hasKey(_activeIdx) && _paths[_activeIdx].length())
        paths.push(_paths.removeAt(_activeIdx))

    if _activeTabOnly
        return 1

    paths.push(_paths*)
    return _count
}

ParseString(ByRef _bytes, _from, _to) {
    ; BOM (EF BB BF) -> the string is UTF-8,
    ; otherwise system ANSI code page
    _enc := "CP0"
    if (_to - _from >= 3
        && IsByte(_bytes, 0xEF, _from)
        && IsByte(_bytes, 0xBB, _from + 1)
        && IsByte(_bytes, 0xBF, _from + 2)) {
        _enc := "UTF-8"
        _from += 3
    }

    ; Trim trailing slash
    while IsChar(_bytes, "\", _to - 1)
        _to--

    _len := _to - _from
    if (_len > 0)
        return StrGet(&_bytes + _from, _len, _enc)

    return ""
}

ParseUInt(ByRef _bytes, _from, _to) {
    _n := 0
    while (_from < _to) {
        _d := NumGet(_bytes, _from, "UChar") - 48  ; "0"
        if (_d < 0 || _d > 9)
            break

        _n := _n * 10 + _d
        _from++
    }
    return _n
}

IsChar(ByRef _bytes, _char, _pos := 0) {
    return NumGet(_bytes, _pos, "UChar") = Asc(_char)
}

IsByte(ByRef _bytes, _byte, _pos := 0) {
    return NumGet(_bytes, _pos, "UChar") = _byte
}

FindChar(ByRef _bytes, _char, _from, _to) {
    _byte := Asc(_char)
    _i := _from
    while (_i < _to) {
        if IsByte(_bytes, _byte, _i)
            return _i

        _i++
    }
    return -1
}


GetTotalActiveTab(ByRef winId, ByRef paths) {
    ; Requests to copy the active path and parses the clipboard
    _clipSaved  := ClipboardAll
    A_Clipboard := ""

    loop, 2 {
        SendMessage(winId, 1075, 2028 + A_Index)  ; copy source/target path

        ClipWait 2
        if !A_Clipboard
            continue

        paths.push([A_Clipboard, "TotalCmd"])
        A_Clipboard := _clipSaved

        return 1
    }

    A_Clipboard := _clipSaved
    return 0
}
