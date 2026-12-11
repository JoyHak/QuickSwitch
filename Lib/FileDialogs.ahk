FillDialog(ByRef editId, ByRef path, _sendEnter := false) {
    ; Fills Edit field by specified handle with "path".
    ; Read the current text in the "File Name"
    ControlGetText, _fileName,, % "ahk_id " editId

    ; Change current path
    ControlFocus,,            % "ahk_id " editId
    ControlSetText,, % path,  % "ahk_id " editId
    ControlGetText, _path,,   % "ahk_id " editId

    if (_path = path) {
        ; Successfully changed
        if !_sendEnter
            return true
        
        ControlSend,, % "{Enter}", % "ahk_id " editId
        Sleep 50
        
        ; Restore filename
        ControlFocus,, % "ahk_id " editId
        ControlSetText,, % _fileName, % "ahk_id " editId
        return true
    }
    return false
}

IsFileDialog(ByRef dialogId, ByRef editId := 0, ByRef sendEnter := false) {
    ; Checks all dialog controls and returns "true"
    ; if required controls found, otherwise returns "false"

    try {
        ControlGet, _buttonId, % "hwnd",, % "Button1", % "ahk_id " dialogId
        ControlGet, _editId,   % "hwnd",, % "Edit1",   % "ahk_id " dialogId
    } catch {
        return false
    }
    
    if !_editId
        return false

    editId := _editId
    
    ; It's a dialog
    ; Get specific controls
    WinGet, _controlList, % "ControlList", % "ahk_id " dialogId

    ; Search for...
    static classes := {SysListView321: 1, SysTreeView321: 2, SysHeader321: 4, ToolbarWindow321: 8, DirectUIHWND1: 16}
    
    ; Find controls and set bitwise flag
    _f := 0
    Loop, Parse, _controlList, `n
    {
        if (_class := classes[A_LoopField])
            _f |= _class
    }
    
    ; Always send `Enter` key in General dialog
    if (_f & 8 && _f & 16)  
        sendEnter := true
    
    ; Check if enough controls found
    return (_f & 8 && _f & 16)
        || (_f & 1 && _f & 4 && _f & 8)
        || (_f = 2)
}

FileDialogs := {}

ReadDialogs() {
    global INI, FileDialogs
    
    IniRead, _dialogs, % INI, % "Dialogs"
    if (_dialogs = "" || _dialogs = "ERROR")
        return
    
    Loop, Parse, _dialogs, `n
    {
        _parts  := StrSplit(A_LoopField, "=")
        FileDialogs[_parts[1]] := _parts[2]
    }
}

WriteDialogs() {
    global INI, FileDialogs
    
    _str := ""
    for _dialog, _action in FileDialogs {
        _str .= _dialog "=" _action "`n"
    }
    
    try {
        IniWrite, % Trim(_str), % INI, % "Dialogs"
    } catch {
        throw Exception("Unable to write file dialogs"
                      , "write file dialogs"
                      , GetFileError(INI, A_LastError, true))      
    }
}