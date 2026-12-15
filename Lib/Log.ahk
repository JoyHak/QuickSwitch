/*
LIBRARY MUST BE IMPORTED FIRST!

Contains functions for displaying and dumping errors, tracing application execution.
Any user notification functions should be placed here.
All unexpected exceptions should passed to `LogException()` in the `catch {}` block.
All expected exceptions should be passed to `LogError()` with a short friendly message, brief reason and technical details.

"ErrorsLog" param must be a path to a write-accessible file (with any extension).
 */

MsgWarn(_text) {
    ; Yes/No, Warn icon, default is "No", always on top without title bar
    MsgBox, % (4 + 48 + 256 + 262144),, % _text
    IfMsgBox, % "yes"
        return true

    return false
}

MsgError(_text) {
    MsgBox, % (4 + 16 + 262144),, % _text
    IfMsgBox, % "yes"
        return true

    return false
}

Terminate(_text := "", _openIssues := true) {
    global ScriptName

    _msg := Trim(_text "`n" ScriptName " will be terminated.")
    if _openIssues {
        _msg .= "`n`nDo you want to report about it?"
        MsgBox, % (4 + 16 + 262144),, % _msg
        IfMsgBox, % "yes"
            TrayIssueTracker()
    } else {
        MsgBox, % (16 + 262144),, % _msg
    }

    ExitApp
}

LogError(_message := "Unknown error", _what := "LogError", _extra := "", _silent := false) {
    return LogException(Exception(_message, _what, _extra), 2, _silent)
}

LogDebug(_text := ">") {
    global ErrorsCount
    ErrorsCount--

    _text := "[DEBUG] " _text
    ; ToolTip % _text
    return LogException(Exception(_text), 2, true)
}

LogException(_ex, _offset := 1, _silent := false) {
    ; Accepts Exception / any custom object with similar attributes
    global ErrorsLog, ErrorsCount, ScriptName

    ; Generate call stack
    _stack := ""
    Loop {
        ; Skip functions from stack using the offset
        _e    := Exception(".", _index := - A_Index - _offset)
        _func := _e.what

        if (_func = _index)
            break

        _stack := _func " > " _stack
    }

    ; Log
    _what := _ex.what
    _msg  := _ex.message

    if !_what {
        _what  := "??"
        _stack := Trim(_stack, " >")
    } else if InStr(_what, "Log", true) {
        _what  := ""
        _stack := Trim(_stack, " >")
    }

    FormatTime, _date,, % "dd.MM HH:mm:ss"
    _text  := _date "    [" _stack _what "]    " _msg "    " _ex.extra "`n"
    _title := ScriptName ": " _what " error"

    try {
        FileAppend, % _text, % ErrorsLog
    } catch {
        MsgBox, % (16 + 262144), % _title, % _text
        _silent := true
    }

    if !_silent
        TrayTip, % _title, % _msg,, 0x2

    ErrorsCount++
    return ""
}

LogInfo(_msg, _silent := false) {
    global ErrorsLog, ScriptName

    FormatTime, _date,, % "dd.MM HH:mm:ss"
    _text  := _date "    " _msg "`n"
    _title := ScriptName " log"

    try {
        FileAppend, % _text, % ErrorsLog
    } catch {
        MsgBox, % (64 + 262144), % _title, % _text
        _silent := true
    }

    if !_silent {
        ; ToolTip % _msg
        TrayTip, % _title, % _text
    }

    return ""
}

LogHeader() {
    ; Header with information about OS and script
    global ErrorsLog, ScriptRepo, IssueTracker
    NT_VERSION  := "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion"

    _name    := A_OSType
    _version := ""
    _build   := A_OSVersion
    _lang    := A_Language
    _bitness := A_Is64bitOS ? "64-bit" : "32-bit"

    try RegRead, _version, % NT_VERSION, % "DisplayVersion"
    try RegRead, _build,   % NT_VERSION, % "CurrentBuild"
    try RegRead, _lang, % "HKEY_CURRENT_USER\Control Panel\International", % "LocaleName"

    ; "ProductName" registry key shows incorrect OS name
    ; https://dennisbabkin.com/blog/?t=how-to-tell-the-real-version-of-windows-your-app-is-running-on#ver_string
    try if !(_name := DllCall("winbrand.dll\BrandingFormatString", "str", "%WINDOWS_LONG%", "str")) {
        try RegRead, _name, % NT_VERSION, % "ProductName"
    }

    FileAppend, % "
    (LTrim
    Report about error: " IssueTracker "
    AHK " A_AhkVersion "
    " _name " " _version " | " _build " " _bitness " " _lang "
    )", % ErrorsLog
}

LogVersion(_enforce := false) {
    global INI, ErrorsLog, ScriptVersion

    _version := A_ScriptName " x" (A_PtrSize * 8) " v" ScriptVersion
    _lastVersion := ""

    if IsFile(INI) {
        _lastVersion := ReadValue("Version", "App", A_Space)
        try WriteValue("Version", _version, "App")
    }

    if (_enforce || _lastVersion != _version) {
        FileAppend, % "`n`n" _version "`n`n", % ErrorsLog
    }
}

KeepLargeErrorsLog := ReadValue("KeepLargeErrorsLog", "App", false)

ClearLog(_maxSizeKb := 7, _enforce := false) {
    global ErrorsLog, KeepLargeErrorsLog

    _size := 0
    if !_enforce {
        try FileGetSize, _size, % ErrorsLog, K
        if (_size < _maxSizeKb)
            return ""

        if KeepLargeErrorsLog
            return ""
    }

    _date := ""
    try {
        FileGetTime, _date, % ErrorsLog, M
        FormatTime, _date, % _date, % "dd.MM HH:mm:ss"
    }

    try FileRecycle, % ErrorsLog ".bak"
    try FileMove, % ErrorsLog, % ErrorsLog ".bak", 1
    catch
        return ""

    return Format("The previous log has been renamed to .bak "
                . "({} KB, last modified {})"
                , _size, _date)
}

InitLog() {
    global INI, ErrorsLog

    try {
        ; Clear the log
        _logClearedMsg := ""
        if IsFile(ErrorsLog)
            _logClearedMsg := ClearLog()

        ; Create log after cleanup / first launch
        if !IsFile(ErrorsLog) {
            LogHeader()
            LogVersion(true)
        } else {
            LogVersion(false)
        }

        if _logClearedMsg
            LogInfo(_logClearedMsg, "NoTrayTip")
    } catch _ex {
        MsgWarn("Unable to initialize the log!`n`n" _ex.what " " _ex.message " " _ex.extra)
    }
}

InitWelcomeMessage() {
    ; Displays welcome notification if no errors occured
    global IsNewUser, ErrorsLog, ErrorsCount, ScriptName, FavoritesDir
    static REG_PATH := "HKEY_CURRENT_USER\Software\QuickSwitch"

    if !IsNewUser {
        return true
    }
    if (ErrorsCount >= 1) {
        return false
    }

    _key := ""
    try RegRead, _key, % REG_PATH, % "SuppressWelcomeMessage"
    if _key
        return true

    try if FavoritesDir {
        ; Favorites tutorial
        FileCreateShortcut, % FavoritesDir, % FavoritesDir "\1_Create links here.lnk",,,            % "1_Create links in `"%FavoritesDir%`"",            % A_WinDir "\System32\shell32.dll",, 123
        FileCreateShortcut, % A_Temp,       % FavoritesDir "\2_Change their icons.lnk",,,           % "2_Change icons to distinguish them",              % A_WinDir "\System32\shell32.dll",, 128
        FileCreateShortcut, % A_AppData,    % FavoritesDir "\3_Edit comments (descriptions).lnk",,, % "3_Edit comments (descriptions) to see the names", % A_WinDir "\System32\shell32.dll",, 134
    }

    try {
        TrayTip, % ScriptName " installed successfully", % "
        (LTrim Join`s
        Open any file dialog (e.g. open notepad.exe and press Ctrl+Shift+S).`n`n
        Press Ctrl+Q to open the Menu.
        )", 100

        IsNewUser := false
        try RegWrite, % "REG_DWORD", % REG_PATH, % "SuppressWelcomeMessage", 1
        return true
    }
    return false
}

;@Ahk2Exe-IgnoreBegin
Timer(R := 0) {
    /*
    Measure script performance
    Start: Timer(1).
    Save:  Timer(0)
    */

    static P := 0, F := 0, Q := DllCall("QueryPerformanceFrequency", "Int64P", F)
    return !DllCall("QueryPerformanceCounter", "Int64P", Q) + (R ? (P := Q) / F : (Q - P) / F)
}
;@Ahk2Exe-IgnoreEnd

GetErrorMessage(_code := "") {
    ; Get readable error message for Windows error code
    ; https://github.com/AutoHotkey/AutoHotkey/blob/9d0f7605ffb5df274abe448c785d36e0551e72ed/source/script2.cpp#L3142-L3166
    if (_code = "")
        _code := A_LastError

    _code += 0   ; cast to Int
    if (_code < 0 || _code > 0x7FFFFFFF) {
        _unsignedCode := (_code < 0) ? _code + 0x100000000 : _code
        _prefix := Format("(0x{:X}) ", _unsignedCode)
    } else {
        _prefix := "(" _code ") "
    }

    _text := ""
    _chars := 2048
    VarSetCapacity(_text, _chars * 2, 0)

    ; FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS
    static FORMAT_MESSAGE_FROM_SYSTEM := 0x1000
    static FORMAT_MESSAGE_IGNORE_INSERTS := 0x200

    _length := DllCall("FormatMessage"
        , "UInt", FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS
        , "Ptr",  0
        , "UInt", _code
        , "UInt", 0
        , "Str",  _text
        , "UInt", _chars
        , "Ptr",  0
        , "UInt")

    if (_length)
        _text := RTrim(_text, "`r`n")

    return _prefix . _text
}

GetFileError(_filePath, _errorCode := "", _isWrite := false) {
    ; Collects debug information about the file.

    if (_errorCode && _errorCode != 183) {
        _extra := GetErrorMessage(_errorCode) . "`n"
    } else {
        _extra := ""
    }

    if !_filePath {
        _extra .= "File path is empty"
    } else if !IsFile(_filePath) {
        _extra .= "File not found"
    } else {
        _attr := ""
        try FileGetAttrib, _attr, % _filePath
        if (_isWrite && InStr(_attr, "R"))
            _extra .= "File is read-only`n"

        _file := FileOpen(_filePath, "r")

        if !IsObject(_file) {
            _extra .= "Unable to get read access"
        } else {
            _extra .= Format("Encoding: {} size: {} KB"
                           , _file.encoding, _file.length >> 10)
        }
        _file.Close()

        if _attr
            _extra .= " attributes: " _attr
    }

    return "`n" _extra "`n"
}