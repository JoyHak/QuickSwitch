/*
Contains tabs getters for different cases. All functions are called from Lib\TotalCommander.ahk
All functions add options to the array by reference and return the number of added paths.
See options and documentation in Lib\MenuFrontend.ahk
*/

WaitForTabs(ByRef tabsDir, ByRef tabsFile, _attempts := 3) {
    ; Waits for access to a file with tabs. Monitors write changes for a dynamic fast timeout instead of Sleep().

    _notificationId := DllCall("FindFirstChangeNotificationW", "ptr", &tabsDir, "int", 1, "uint", 17)
    if (_notificationId = -1)
       throw Exception("Tabs directory doesn't exist"
                     , "TotalCmd tabs"
                     , "Please create it manually: '" tabsDir "'")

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
        , "`nWatcher result: " _result " Last error: " A_LastError "`n"
        . ValidateFile(tabsFile))
}

FindByte(ByRef haystack, _byte, _from, _to) {
    ; Returns offset of the first `_byte` in [_from, _to), 
    ; or -1 if it isn't there.
    _i := _from
    while (_i < _to) {
        if (NumGet(haystack, _i, "UChar") = _byte)
            return _i
        _i++
    }
    return -1
}

SkipByteOrderMark(ByRef haystack, _pos, _end) {
    ; Skips UTF-8 BOMs, returns the new position.
    while (_pos + 2 < _end
        && NumGet(haystack, _pos,     "UChar") = 0xEF
        && NumGet(haystack, _pos + 1, "UChar") = 0xBB
        && NumGet(haystack, _pos + 2, "UChar") = 0xBF) {
        _pos += 3
    }
    return _pos
}

BytesToString(ByRef bytes, _from, _to) {
    ; Decode as UTF-8 first.
    ; If the line contains the replacement character (�),
    ; decode as CP1251.  
    _len := _to - _from
    if (_len <= 0)
        return ""
    
    _text := StrGet(&bytes + _from, _len, "UTF-8")
    if InStr(_text, Chr(0xFFFD))
        _text := StrGet(&bytes + _from, _len, "CP1251")
    
    return _text
}

IsByte(ByRef haystack, _needle, _pos := 0) {
    return (NumGet(haystack, _pos, "UChar") = _needle)
}

ParseTotalTabs(ByRef tabsFile, ByRef paths, _activePaneOnly := false, _activeTabOnly := false, _showLockedTabs := false) {
    /*
    Parses tabsFile:
    - "activetab" key contains active tab index (zero-based).
    - "activetabs" section contains tabs from active pane.
    - "inactivetabs" section contains tabs from other pane.
    Returns number of added paths.

    Cyrillic characters are encoded incorrectly,
    so we must read raw bytes and convert them to valid UTF-8
    https://www.ghisler.ch/board/viewtopic.php?t=88308
    */
    _activeIdx := 0
    _paths  := []

    if !(_f := FileOpen(tabsFile, "r"))
        return 0

    _size := _f.Length
    VarSetCapacity(_bytes, _size + 1, 0)
    _f.RawRead(_bytes, _size)
    _f.Close()
    
    ; Important characters from tabs file
    static CHR_LF      := 10
         , CHR_CR      := 13
         , CHR_EQUALS  := 61
         , CHR_BRACKET := 91
         , CHR_I       := 105
         , CHR_0       := 48

    ; Each line contains key=value pair.
    ; Some keys start with a number, 
    ; so we'll check their last letters (before "=").
    static KEY_PATH      := 104
         , KEY_ACTIVETAB := 98
         , KEY_OPTIONS   := 115
    
    _pos := 0
    while (_pos < _size) {
        ; Find the line [_lineStart, _lineEnd), without trailing CR
        _lineStart := _pos
        _lineEnd := FindByte(_bytes, CHR_LF, _pos, _size)
        if (_lineEnd < 0)
            _lineEnd := _size
        
        _pos := _lineEnd + 1
        if (_lineEnd > _lineStart && IsByte(_bytes, CHR_CR, _lineEnd - 1))
            _lineEnd--
        if (_lineEnd <= _lineStart)
            continue

        ; Every `continue` now skips the next line

        ; Section headers start with "["
        ; "[inactivetabs]" ends the active pane
        if IsByte(_bytes, CHR_BRACKET, _lineStart) {
            if (_activePaneOnly && IsByte(_bytes, CHR_I, _lineStart + 1))
                break
                
            continue
        }

        ; Each line contains key=value pairs
        _chr_equals := FindByte(_bytes, CHR_EQUALS, _lineStart, _lineEnd)
        if (_chr_equals < 0)
            continue
        
        _key := NumGet(_bytes, _chr_equals - 1, "UChar")
        _valStart := _chr_equals + 1

        if (_key = KEY_PATH) {
            _valStart := SkipByteOrderMark(_bytes, _valStart, _lineEnd)
            _path := BytesToString(_bytes, _valStart, _lineEnd)
            _paths.push([RTrim(_path, "\ "), "TotalCmd"])
        } else if (_key = KEY_ACTIVETAB && !_activeIdx) {
            _activeIdx := 1 + BytesToString(_bytes, _valStart, _lineEnd)
        } else if (_key = KEY_OPTIONS && !_showLockedTabs) {
            ; Options look like 1|0|0|...
            ; the 10th bit is the lock flag
            if IsByte(_bytes, CHR_0, _valStart + 10)
                continue
            
            ; The previous path was locked
            if _activeTabOnly
                _paths[_paths.length()] := []   ; mark as removed
            else
                _paths.pop()
            
            ; If the path to the left of `_activeIdx` was removed 
            ; - shift `_activeIdx` to the left
            if (_paths.length() < _activeIdx)
                _activeIdx--
        }
    }
    
    ; Push the active path to the array first
    _count := _paths.length()
    if (_paths.hasKey(_activeIdx) && _paths[_activeIdx].length())
        paths.push(_paths.removeAt(_activeIdx))
        
    if _activeTabOnly
        return 1

    paths.push(_paths*)
    return _count
}

GetTotalActiveTab(ByRef winId, ByRef paths) {
    ; Sends script to TotalCmd and parses the clipboard.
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
