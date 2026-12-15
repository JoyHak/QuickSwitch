ElevatedApps := {updated: false}

AddElevatedName(ByRef processId) {
    ; Updates the dictionary by "processId" key.
    ; Returns true if script isn't elevated and value is added
    global ElevatedApps

    if (A_IsAdmin || ElevatedApps.hasKey(processId))
        return false

    ElevatedApps.updated := true
    ElevatedApps[processId].elevated := IsProcessElevated(processId)
    ElevatedApps[processId].name := Format("{} ({})", GetProcessName(processId), processId)
    return true
}

LogElevatedNames(_silent := false) {
    ; Logs elevated processes names.
    ; Non-existing processes are deleted
    global ElevatedApps, ScriptName

    if !(ElevatedApps.updated)
        return ""

    ElevatedApps.updated := false
    _names := ""
    for _pid, _info in ElevatedApps {
        try {
            _isClosed := !ProcessExist(_pid)
            if _isClosed
                _info.name .= " [closed]"

            if _info.elevated
                _names .= _info.name . ", "

            if _isClosed
                ElevatedApps.delete(_pid)

        } catch _ex {
            LogException(_ex, 1, _silent)
        }
    }

    _names := RTrim(_names, ", ")

    LogError("
     (LTrim
       Unable to get paths from " _names "
       Run this apps as non-admin or run " ScriptName " as admin | with UI access
     )"
    , "admin permission", , _silent)
    
    if MsgWarn("Unable to get paths from " _names "`n`nRestart " ScriptName " as admin?")
        return Restart(, true)

    return _names
}

IsAppElevated(ByRef processId) {
    global ElevatedApps
    return !A_IsAdmin && ElevatedApps.hasKey(processId) && ElevatedApps[processId].elevated
}

IsProcessElevated(ByRef processId) {
    ; Checks if the process is running as administrator
    ; https://www.autohotkey.com/boards/viewtopic.php?t=26700

    static PROCESS_QUERY_INFORMATION         := 0x0400
    static PROCESS_QUERY_LIMITED_INFORMATION := 0x1000
    static TOKEN_QUERY                       := 0x0008
    static TOKEN_QUERY_SOURCE                := 0x0010
    static TOKEN_ELEVATION                   := 20
    static advapi := DllCall("LoadLibrary", "str", "advapi32.dll", "ptr")

    ; For debugging only
    _what := GetProcessName(processId) . " admin permission"
    _pid  := ". PID: " . processId

    _process := DllCall("OpenProcess", "UInt", PROCESS_QUERY_INFORMATION, "Int", False, "UInt", processId, "Ptr")
    if ((_process = 0) || (_process = -1)) {
        _process := DllCall("OpenProcess", "UInt", PROCESS_QUERY_LIMITED_INFORMATION, "Int", False, "UInt", processId, "Ptr")

        if ((_process = 0) || (_process = -1))
            throw Exception("Unable to open process", _what, "kernel32!OpenProcess(" processId ")" _pid)
    }

    if !(DllCall("advapi32\OpenProcessToken", "Ptr", _process, "UInt", TOKEN_QUERY | TOKEN_QUERY_SOURCE, "Ptr*", _token := 0)) {
        DllCall("CloseHandle", "Ptr", _process)

        throw Exception("Unable to get token", _what, "advapi32!OpenProcessToken(" _process ")" _pid)
    }

    if !(DllCall("advapi32\GetTokenInformation", "Ptr", _token, "Int", TOKEN_ELEVATION, "UInt*", _isElevated := 0, "UInt", 4, "UInt*", _size := 0)) {
        DllCall("CloseHandle", "Ptr", _token)
        DllCall("CloseHandle", "Ptr", _process)

        throw Exception("Unable to get privileges", _what, "advapi32!GetTokenInformation(" _token ")" _pid)
    }

    DllCall("CloseHandle", "Ptr", _token)
    DllCall("CloseHandle", "Ptr", _process)

    return _isElevated
}