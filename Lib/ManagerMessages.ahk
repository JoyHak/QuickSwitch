; Contains file manager request senders
; Returns true on success

SendMessage(ByRef winId, _message := 74, ByRef wParam := 0, ByRef lParam := 0) {
    try {
        SendMessage, % _message, % wParam, % lParam,, % "ahk_id " winId
        return ErrorLevel
    } catch _ex {
        throw Exception("Unable to send message"
                      , GetProcessName(winId) " message"
                      , Format("`nHWND: {:d} Message: {} wParam: {} lParam: {}`nDetails: {}"
                      , winId, _message, wParam, lParam, _ex.what " " _ex.message " " _ex.extra))
    }
}

SendMessageW(_winId, _message := 74, _wParam := 0, _lParam := 0) {
    return DllCall("SendMessageW", "Ptr", _winId, "Uint", _message, "Ptr", _wParam, "Ptr", _lParam)
}

SendExplorerPath(ByRef winId, _path) {
    try {
        _shellApp := 0
        _shellApp := ComObjCreate("Shell.Application")
        
        for _win in _shellApp.windows {
            if (winId != _win.hwnd)
                continue
            
            ; Remove the added quotes
            if IsStr(_path, Chr(34), 1)
                _path := SubStr(_path, 2)
            if IsStr(_path, Chr(34), StrLen(_path))
                _path := SubStr(_path, 1, StrLen(_path) - 1)

            ; Preserve UNC prefixes
            _path := StrReplace(_path, "/", "\")
            if IsStr(_path, "\\", 1)
                _path := RTrim(_path, "\")
            else
                _path := Trim(_path, "\")
            
            _win.Navigate(_path)
            break
        }
    } catch _ex {
        if InStr(_ex.Message, "0x800704C7") {
            ; Canceled by user
            return
        }
        
        LogException(_ex)
    } finally {
        if _shellApp
            ObjRelease(_shellApp)
    }
}

SendTotalInternalCmd(ByRef processId, _cmd) {
    ; Internal commands can be found in totalcmd.inc
    WinGet, _winId, % "id", % "ahk_pid " processId
    return SendMessage(_winId, 1075, _cmd)
}

SendTotalUserCmd(ByRef winId, ByRef cmd) {
    ; Command must be defined as "EM_..." in usercmd.ini (may be user-defined filename)
    VarSetCapacity(_copyData, A_PtrSize * 3)
    VarSetCapacity(_result, StrPut(cmd, "CP0"))
    _size := StrPut(cmd, &_result, "CP0")

    ; EM command (user-defined): Asc("E") + 256 * Asc("M")
    NumPut(19781, _copyData, 0, "Ptr")
    NumPut(_size, _copyData, A_PtrSize, "UInt")
    NumPut(&_result , _copyData, A_PtrSize * 2, "Ptr")

    ; Send data without recieve
    return SendMessage(winId, 74, 0, &_copyData)
}

;─────────────────────────────────────────────────────────────────────────────
;
SendXyplorerScript(ByRef winId, ByRef script) {
;─────────────────────────────────────────────────────────────────────────────
    ; "script" param must be one-line string prefixed with ::
    _size := StrLen(script)
    VarSetCapacity(_copyData, A_PtrSize * 3, 0)

    ; CopyData command with text mode
    NumPut(4194305, _copyData, 0, "Ptr")
    NumPut(_size * 2, _copyData, A_PtrSize, "UInt")
    NumPut(&script, _copyData, A_PtrSize * 2, "Ptr")

    ; Send data without recieve
    return SendMessage(winId, 74, 0, &_copyData)
}

;─────────────────────────────────────────────────────────────────────────────
;
SendConsoleCommand(ByRef winId, _command) {
;─────────────────────────────────────────────────────────────────────────────
    ; Send command to external cmd.exe
    try {
        ControlSend,, % "{Text}" _command "`n", % "ahk_id " winId
        LogInfo("Executed console command: " _command, "NoTraytip")
    } catch _ex {
        throw Exception("Unable to send console command"
                      , "console"
                      , Format("`nCommand: [{}]  HWND: {:d}`nDetails: {}`n"
                      , _command, winId, _ex.what " " _ex.message " " _ex.extra))
    }
}