/*
This is the Context Menu which allows to select the any path/option.
Displayed and actual paths are independent of each other,
which allows menu to display anything (e.g. short path)
*/

LoadIcon(_icon, _iconNumber := 1, _options := "") {
    global IconsDir, IconsSize

    _file := _icon
    if !FileExist(_file) {
        _file := IconsDir "\" _icon
    }
    if !FileExist(_file) {
        for _, _ext in ["ico", "png", "jpg", "jpeg", "tiff", "tif", "bmp", "gif"] {
            _file := IconsDir "\" _icon "." _ext
            if FileExist(_file) {
                break
            }
        }
    }

    if !_options
        _options := "w" IconsSize * 2 " h" IconsSize * 2 " Icon" _iconNumber

    _id := LoadPicture(_file, _options, _type)
    if !_id
        throw Exception("Icon not found", "LoadPicture", _icon)
        
    _type := (_type = 1) ? "HICON" : "HBITMAP"

    return _type ":*" _id
}

CreateIcon(_icon, _iconNumber := 1) {
    global IconsDir, IconsSize, Last
    
    static icons := {}
    if (IconsDir != Last.IconsDir || IconsSize != Last.IconsSize) {
        ; Clean up cache
        for _, _id in icons {
            _arr := StrSplit(_id, ":*")
            switch _arr[1] {
            case "HICON":
                DllCall("DestroyIcon", "ptr", _arr[2] + 0)
            case "HBITMAP":
                DllCall("DeleteObject", "ptr", _arr[2] + 0)
            }
        }
    
        icons := {}
    }
    
    _hash := _icon . _iconNumber
    if !icons.hasKey(_hash) {
        ; Cache handle to the icon
        icons[_hash] := LoadIcon(_icon, _iconNumber)
    }    
    
    return icons[_hash]
}

AddMenuTitle(_title) {
    Menu, % "ContextMenu", % "Add", % _title, % "Dummy"
    Menu, % "ContextMenu", % "Disable", % _title
}

AddMenuIcon(_title, _icon, _iconNumber := 1, _isToggle := false) {
    /*
    Adds an icon to a menu item. If icons are disabled, adds a check mark.

    _icon:          absolute / relative to IconsDir path to the image resource.
    _iconNumber:    postive number from non-ICO resource.
    _isToggle:      add check mark if ShowIcons is false.
    */
    global ShowIcons, IconsDir, IconsSize

    try {
        if ShowIcons {
            Menu, % "ContextMenu", % "Icon", % _title, % CreateIcon(_icon, _iconNumber),, % IconsSize
        } else if (_isToggle != -1) {
            Menu, % "ContextMenu", % _isToggle ? "Check" : "UnCheck", % _title
        }
    } catch _ex {
        ShowIcons := false

        _what  := "icon"
        _extra := "`n" _ex.Message " [" _title "]"

        _msg := "Icon not found: '" _ex.Extra "'. "
        if !FileExist(IconsDir)
            _msg .= "Make sure the specified icon location exists."
        else if !FileExist(_icon)
            _msg .= "Make sure the icon exists."

        return LogError(_msg, _what, _extra)
    }
}

AddMenuOption(_title, _function, _isToggle := false, _type := "Radio") {
    ; Underline the first letter to activate using keyboard
    _item := "&" _title
    Menu, % "ContextMenu", % "Add", % _item, % _function, % _type

    if (_type && _isToggle != -1) {
        _title .= (_isToggle ? "On" : "Off")
    }

    ; Add icon with a postfix depending on the toggle
    AddMenuIcon(_item, _title, 1, _isToggle)
}

AddMenuOptions() {
    global DialogAction

    Menu, % "ContextMenu", % "Add"
    AddMenuTitle("Options")

    AddMenuOption("AutoSwitch", "ToggleAutoSwitch", DialogAction = 1)
    AddMenuOption("BlackList",  "ToggleBlackList",  DialogAction = -1)
}

AddMenuHelpers() {
    Menu, % "ContextMenu", % "Add"
    AddMenuOption("Refresh",    "UpdateMenu",,   "")
    AddMenuOption("Settings",   "ShowSettings",, "")
}

;─────────────────────────────────────────────────────────────────────────────
;
AddMenuPaths(ByRef paths, _offset := 0) {
;─────────────────────────────────────────────────────────────────────────────
    ; Array must be array of arrays: [path, icon, iconNumber?, title?]
    ; If the "title" of menu item is specified, it will be used instead of short path.
    global ShortPath, PathNumbers
    
    _callback := Func("SelectPath").Bind(paths, _offset)

    for _index, _options in paths {
        _title := "&"

        if (PathNumbers && (_index < 10))
            _title .= _index " "
        if (_options.hasKey(4) && _options[4])
            _title .= _options[4]
        else if ShortPath
            _title .= GetShortPath(_options[1])
        else
            _title .= _options[1]

        Menu, % "ContextMenu", % "Insert",, % _title, % _callback
        
        _pos := (_index + _offset) . "&"
        if _options.hasKey(3)
            AddMenuIcon(_pos, _options[2], _options[3] + 0)
        else
            AddMenuIcon(_pos, _options[2])
    }
}

DeleteMenu() {
    try Menu, % "ContextMenu", % "Delete"
}

;─────────────────────────────────────────────────────────────────────────────
;
CreateMenu() {
;─────────────────────────────────────────────────────────────────────────────
    global
    DeleteMenu()
    
    IsMenuUpdateForced := false
    MenuStack := []

    if ShowPinned
        MenuStack.Push(PinnedPaths*)
    if ShowFavorites
        MenuStack.Push(FavoritePaths*)
    if ShowManagers
        MenuStack.Push(ManagersPaths*)
    if ShowClipboard
        MenuStack.Push(ClipboardPaths*)

    if MenuStack.Length() {
        local _offset := 0
        if (ShowPinned && !PinnedPaths.length()) {
            AddMenuTitle("Hold " PinKey " and click on any path to pin it")
            _offset++
        }
        if (ShowFavorites && !FavoritePaths.length()) {
            AddMenuTitle("Create .lnk in '" FavoritesDir "' dir to make it favorite")
            _offset++
        }

        if DeleteDuplicates
            MenuStack := GetUniqPaths(MenuStack)

        MenuStack.RemoveAt(PathLimit + 1, MenuStack.Length())
        AddMenuPaths(MenuStack, _offset)

        if !IsDialogClosed
            AddMenuOptions()

        AddMenuHelpers()
    } else {
        AddMenuTitle("No available paths")

        if LogElevatedNames() {
            AddMenuTitle("Restart as admin")
        } else if ShowManagers {
            local _winIdList := ""
            WinGet, _winIdList, % "list", % "ahk_group ManagerClasses"
            if _winIdList {
                AddMenuTitle("Close locked tabs")
                AddMenuTitle("Close special tabs like 'This PC'")
            } else {
                AddMenuTitle("Open any file manager first")
            }
        }
        AddMenuHelpers()
    }

    Menu, % "ContextMenu", % "Color", % MenuColor
    return true
}

;─────────────────────────────────────────────────────────────────────────────
;
ShowMenu(_posX := "", _posY := "") {
;─────────────────────────────────────────────────────────────────────────────
    /*
    Rafaello: to prevent the Menu from stuck on the screen (issue #88),
    we must first activate the hidden (main) app window by its handle (A_ScriptHwnd):
    https://github.com/AutoHotkey/AutoHotkey/blob/16ea5db9247812593c53bbb0444422524cf1a1df/source/script_menu.cpp#L1389
    https://github.com/AutoHotkey/AutoHotkey/blob/16ea5db9247812593c53bbb0444422524cf1a1df/source/script_menu.cpp#L1429

    In rare cases, app window will suddenly appear in the middle of the screen, closing the file dialog.
    This occurs inside WinActivate() after WinShow() call if IsIconic() is `true`:
    https://github.com/AutoHotkey/AutoHotkey/blob/16ea5db9247812593c53bbb0444422524cf1a1df/source/window.cpp#L182
    To prevent this we must use different approach, see SetForegroundWindow() in Lib\Windows.ahk
    */
    global IsDialogClosed, IsMenuUpdateForced, DialogId

    if (_posX = "" || _posY = "") {
        if IsDialogClosed {
            ; Use last position to avoid Menu "jumping" after each click
            static lastPosX := 0, lastPosY := 0
            _posX := lastPosX
            _posY := lastPosY
        } else {
            WinGetPos, _posX, _posY,,, % "ahk_id " DialogId
            if _posY
                _posY += 100  ; position just below the dialog title
        }
    }
    if (_posX = "" || _posY = "") {
        ; Unable to get position
        return false
    } else {
        ; Save position for future re-use
        lastPosX := _posX
        lastPosY := _posY
    }

    SetForegroundWindow(A_ScriptHwnd)  ; file dialog is not active anymore!

    _menuId := MenuGetHandle("ContextMenu")
    if (!_menuId || IsMenuUpdateForced) {
        ; The Menu doesn't exist yet or must be re-created
        IsMenuUpdateForced := false
        CreateMenu()
        _menuId := MenuGetHandle("ContextMenu")
    }

    /*
    FuPeiJiang: to fix menu problems, TrackPopupMenuEx() is called directly.
    The return value is the menu-item identifier of the item that the user selected.
    If the user cancels the Menu without making a selection, or if an error occurs, the return value is zero.
    https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-trackpopupmenuex

    Rafaello: to enforce returning from TrackPopupMenuEx() to ShowMenu(),
    polling is used using SetTimer() which calls HideMenu().
    If the menu does not respond for a long time and the active window has already changed,
    the menu will be hidden automatically.
    */
    _HideMenu := RegisterCallback("HideMenu", "F")
    DllCall("SetTimer"
        , "Ptr", A_ScriptHwnd, "Ptr", _timerId := 1
        , "UInt", 1000  ; polling time in milliseconds
        , "Ptr", _HideMenu)

    _cmd := DllCall("TrackPopupMenuEx"
        , "Ptr", _menuId
        , "Uint", 0x100  ; TPM_LEFTALIGN | TPM_LEFTBUTTON | TPM_RETURNCMD
        , "int", _posX, "int", _posY
        , "Ptr", A_ScriptHwnd  ; handle to the activated app window that will own the Menu
        , "Ptr", 0)

    DllCall("KillTimer",  "Ptr", A_ScriptHwnd, "Ptr", _timerId)
    DllCall("GlobalFree", "Ptr", _HideMenu, "Ptr")

    if (_cmd) {
        ; Execute menu action (send WM_COMMAND)
        return SendMessageW(A_ScriptHwnd, 0x0111, _cmd)
    }

    ; Switch windows focus
    _activeId := WinGetActive()
    if (_activeId != A_ScriptHwnd) {
        ; Activate current visible window
        SetForegroundWindow(_activeId)
    } else {
        ; Activate file dialog again
        SetForegroundWindow(DialogId)
    }
}

EnforceShowMenu() {
    ; Enforces menu display. Used by Tray menu and special global shortcut.
    global DialogId, IsDialogClosed
    MouseGetPos, _mouseX, _mouseY

    _activeId := WinGetActive()
    if (_activeId != DialogId
     && _activeId != A_ScriptHwnd) {
        DialogId := _activeId
        IsDialogClosed := true
    }
    
    static isInitalized := false
    if !isInitalized {
        GetPaths()
        isInitalized := true
    }

    ShowMenu(_mouseX, _mouseY)
}

HideMenu(_winId, _wmTimer, _timerId, _tickCount) {
    _id := WinGetActive()
    if (_id = _winId)
        return _winId

    _newId := SetForegroundWindow(_winId)
    if (_newId = _winId)
        DllCall("KillTimer", "Ptr", _winId, "Ptr", _timerId)

    return _newId
}