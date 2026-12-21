/*
Contains all global variables necessary for the application.
Classes are intentionally not used due to their inconsistent behavior on v1.1.

Сontains functions for reading and writing data to the disk.
config must be a path to a write-accessible file with UTF-16 LE BOM encoding:
https://www.autohotkey.com/docs/v1/lib/IniRead.htm

Contains validators that are responsible for parsing and rolling back incorrect values from Settings
back to values from the snapshot (Last) and disabling certain options when values are empty.
Validators can change input variables by reference if it is incorrect.
After that variables would be saved on disk.
*/

LastTabSettings := 1
IsFromSettings  := false
IsMenuUpdateForced := true
ConfigTimestamp := ""

; Options from "Reset" tab
DeleteDialogs   := false
DeletePinned    := false
DeleteFavorites := false
DeleteClipboard := false
DeleteKeys      := false
NukeSettings    := false

_Or(a, b) {
    ; Can be replaced with (a || b) in v2
    return a ? a : b
}

SetDefaultLastValues() {
    /*
    A snapshot of the main values that will be used in the Settings.
    `Validate*` functions may roll back an invalid value from this snapshot.
    You can find the meaning of each option in the Lib\SettingsFronted.ahk
    */
    global Last
    
    ; Menu behavior
    Last.ShowManagers        :=  true
    Last.AutoStartup         :=  true
    Last.PathNumbers         :=  true
    Last.DeleteDuplicates    :=  true
    Last.ShowIcons           :=  true
    Last.ShowNoSwitch        :=  true
    Last.ShowAfterSettings   :=  true
    Last.SendEnter           :=  true
    
    Last.AutoSwitch          :=  false
    Last.ShowAlways          :=  false
    Last.ShowAfterSelect     :=  false
    Last.BlackListProcess    :=  false

    Last.ActivePaneOnly      :=  false
    Last.ActiveTabOnly       :=  false
    Last.ShowAllDesktops     :=  false
    Last.ShowLockedTabs      :=  false
    
    ; Special paths
    Last.ShowFavorites       :=  false
    Last.ShowPinned          :=  false
    Last.ShowClipboard       :=  false
    
    ; Short path
    Last.ShortPath           :=  false
    Last.ShortenEnd          :=  false
    Last.ShowDriveLetter     :=  false
    Last.ShowFirstSeparator  :=  false
    
    ; "App" tab
    Last.SaveUiPosition      :=  false
    Last.KeepLargeErrorsLog  :=  false
;@Ahk2Exe-IgnoreBegin
    ; "App" tab for .ahk version only
    Last.ShowAfterRestart    :=  false
    Last.ShowUiAfterRestart  :=  false
    Last.ShowOpenDialog      :=  false
    Last.ShowSaveAsDialog    :=  false
    Last.SaveLastTab         :=  true
    Last.LastTabSettings     :=  1
    
    Last.RestartMousePlaceholder := ""  ; user-friendly placeholder
    Last.RestartKey   := "^sc1F"        ; Ctrl+S
    Last.RestartWhere := "ahk_exe notepad++.exe"
    Last.UiPosX       := 0
    Last.UiPosY       := 0
;@Ahk2Exe-IgnoreEnd
    
    ; Short path
    Last.DirsCount     := 3
    Last.DirNameLength := 20
    Last.PathLimit     := 9
    Last.PathSeparator := "\"
    Last.ShortNameIndicator := ".."
    
    ; Appearance
    global DarkTheme    := IsDarkTheme()
    Last.DarkTheme      := false
    Last.DefaultColor   := ""
    Last.DarkColor      := "202020"
    Last.LightColor     := "FFFFFF"
    Last.MenuColor      := DarkTheme ? Last.DarkColor : Last.DefaultColor
    Last.GuiColor       := DarkTheme ? Last.DarkColor : Last.DefaultColor
    
    Last.IconsSize      := 25
    Last.MainFontSize   := 10
    Last.MenuFontSize   := 0
    Last.MainFont       := "Tahoma"
    Last.MenuFont       := ""
    Last.FavoritesDir   := "Favorites"
    Last.IconsDir       := "Icons"
    Last.MainIcon       := Last.IconsDir "\QuickSwitch.ico"
    
    ; May not exist if user wants .exe only
    if !IsFile(Last.MainIcon)
        Last.MainIcon := ""
    if !IsPath(Last.IconsDir)
        Last.IconsDir := ""
    
    ; Menu behavior
    Last.ListerIndex      := 0
    Last.AutoSwitchIndex  := 1
    Last.AutoSwitchTarget := "ManagersPaths"
    
    ; User-friendly placeholders
    Last.PinMousePlaceholder     := "Right"
    Last.MainMousePlaceholder    := ""
    Last.EnforceMousePlaceholder := "Ctrl+Shift+Win+0"  ; Parsed in GetMouseList()
    ; Actual hotkeys
    Last.PinKey                  := "RButton"
    Last.MainKey                 := "^sc10"  ; Ctrl+Q
    Last.EnforceKey              := Last.EnforceMousePlaceholder    
}

RestoreGlobalValues() {
    /*
    Sets global values for Settings.
    Settings can operate with global variables only
    so we must assign global vars.
    */
    global
    
    local _key, _value
    for _key, _value in Last {
        %_key% := _value
    }
}

SnapshotGlobalValues() {
    /*
    Saves a snapshot of global values for settings.
    If the global value is the same as the value from snapshot, 
    some functions won't do extra work. 
    */
    global
    
    local _key, _
    for _key, _ in Last {
        Last[_key] := %_key%
    }
}

WriteValues() {
    /*
    Calls validators and writes global variables to config.

    The boolean (checkbox) values is writed immediately.
    The individual special values are checked before writing.
    Each validator can change the value of a global variable if it is incorrect.
    */
    global
    
    PinKey     := _Or(PinMousePlaceholder,      PinKey)
    MainKey    := _Or(MainMousePlaceholder,     MainKey)
    EnforceKey := _Or(EnforceMousePlaceholder,  EnforceKey)

    ValidateKey(      "PinKey",        PinKey,      "",  "Off",  "Dummy")  ; Validate but don't use
    ValidateKey(      "MainKey",       MainKey,     "",  "Off",  "ShowMenu")
    ValidateKey(      "EnforceKey",    EnforceKey,  "$", "On",   "EnforceShowMenu")
    ValidateColor(    "GuiColor",      GuiColor)
    ValidateColor(    "MenuColor",     MenuColor)
    ValidateMenuFont(  MenuFont,       MenuFontSize)
    ValidateFont(     "MainFont",      MainFont)
    ValidateTrayIcon( "MainIcon",      MainIcon)
    ValidateDirectory("IconsDir",      IconsDir,      ShowIcons)
    ValidateDirectory("FavoritesDir",  FavoritesDir,  ShowFavorites)
    local _values := ""

;@Ahk2Exe-IgnoreBegin
    RestartKey := _Or(RestartMousePlaceholder,  RestartKey)
    ValidateKey(     "RestartKey",     RestartKey,  "~", "On",   "RestartApp")
    
    if (IsSet(SaveLastTab) && !SaveLastTab)
        Last.Delete("LastTabSettings")
;@Ahk2Exe-IgnoreEnd

    local _key, _
    for _key, _ in Last {
        _values .= "`n" _key "=" %_key%
    }

    try {
        IniWrite, % Trim(_values, "`r`n"), % App.Config, % "Global"
        FileGetTime, ConfigTimestamp, % App.Config, M
    } catch {
        LogError("Please create config with UTF-16 LE BOM encoding manually: '" App.Config "'"
               , "config"
               , GetFileError(App.Config, A_LastError, true))
    }
}

ReadValues() {
    ; Reads values from config and updates global variables
    global

    local _line := "", _section := ""
        , _array, _key, _value, _ex
    
    try {
        App.PinnedPaths := ""
        local _FileEncoding := A_FileEncoding
        FileEncoding, % "UTF-16"

        Loop, Read, % App.Config
        {
            _line := A_LoopReadLine
            if IsStr(_line, "[", 1) {
                _section := Trim(_line, "[] ")
                continue
            }

            _array := StrSplit(_line, "=")
            _key   := _array[1]
            _value := _array[2]

            switch _section {
            case "global":
                ; Settings UI can operate with global variables only
                ; so we must assign global vars
                if Last.HasKey(_key)
                    %_key% := _value
            case "app":
                ; Internal data
                if App.HasKey(_key)
                    App[_key] := _value
            case "dialogs":
                ; Options tied to specific file dialogs
                if (_key := Trim(_key, "_ "))
                    FileDialogs[_key] := _value
            }
        }
    } catch _ex {
        LogException(_ex)
    } finally {
        FileEncoding, % _FileEncoding
    }

    if App.PinnedPaths {
         loop, parse, % App.PinnedPaths, `|
         {
             PinnedPaths.push([A_LoopField, "Pin"])
         }
    }
    App.Delete("PinnedPaths")
    FileGetTime, ConfigTimestamp, % App.Config, M
}

OnExitWrite() {
    global App, ConfigTimestamp
    global FileDialogs, PinnedPaths
    
    ; Close the MsgBox about waiting for other 
    ; instance to close if it appears
    _close := false
    _write := true
    
    FileGetTime, _time, % App.Config, M
    if (_time && ConfigTimestamp 
     && _time != ConfigTimestamp) {
        _close := true
        _write := MsgWarn("
        (LTrim
        Do you want to write new values from " App.Name "?`n
        You manually changed the config and your values will be overwritten.
        )")
    }
    
    if _close
        CloseMsgBoxes()
    if !_write
        return
    
    if !(_ini := FileOpen(App.Config, "rw", "UTF-16"))
        return LogError("Unable to open config"
                    , , GetFileError(App.Config, A_LastError, true))

    ; Preserve all variables from Global section
    _isGlobal := false
    _data := "[Global]`r`n"
    while (!_ini.AtEOF) {
        _line := _ini.ReadLine()
        if IsStr(_line, "[", 1) {
            if _isGlobal {
                ; The beginning of a new section and
                ; the Global has already been read
                break
            }
            _isGlobal := (_line = "[Global]`r`n")
        } else if _isGlobal {
            _data .= _line
        }
    }

    ; Overwrite other sections
    _data .= "[App]"
    if PinnedPaths.Length() {
        _data .= "`r`nPinnedPaths="
        for _index, _arr in GetUniqPaths(PinnedPaths) {
            if (_index > 1)
                _data .= "|" . _arr[1]
            else
                _data .= _arr[1]
        }
    }
    if App.Count() {
        for _key, _value in App {
            _data .= "`r`n" _key "=" _value
        }    
    }
    if FileDialogs.Count() {
        _data .= "`r`n[Dialogs]`r`n"
        for _dialog, _action in FileDialogs {
            if (_dialog && _action)
                _data .= _dialog "=" _action "`r`n"
        }
    }
    try {
        _ini.Pos := 0
        _ini.Length := 0
        
        _ini.Write(_data)
        _ini.Close()
    } catch _ex {
        LogException(_ex)
    }
}

ValidateKey(_paramName, ByRef sequence, _prefix := "", _state := "On", _function := "") {
    /*
    Converts `sequence` to scancodes or internal mouse buttons.
    Replaces modifier names to standard modifiers symbols:  ! ^ + #

    If successfully converted and registered as a hotkey, returns true.
    Disables old key bound to `_function` (if any).
    */
    static hotkeys := {}

    try {
        if !sequence {
            if hotkeys.HasKey(_paramName) {
                ; Unregister hotkey
                Hotkey, % hotkeys[_paramName], % "Off"
                hotkeys.Delete(_paramName)
            }
            return false
        }

        ; Early return: set state for existing hotkey
        if (!_function && hotkeys.HasKey(_paramName)) {
            Hotkey, % hotkeys[_paramName], % _state
            return true
        }

        if (sequence ~= "i)sc[a-f0-9]+") {
            ; Already converted to Scan Code
            _key := sequence
        } else if (GetMouseList("isMouse", sequence)) {
            ; Convert mouse button from friendly to internal name
            _key := GetMouseList("convertMouse", sequence)
        } else if (GetMouseList("isSpecial", sequence)) {
            ; Don't convert, use hook
            _key    := sequence
            _prefix := "$"
        } else {
            ; Convert sequence to Scan Code
            _key := ""
            Loop, parse, sequence
            {
                if (!(A_LoopField ~= "[\!\^\+\#<>]")
                  && _code := GetKeySC(A_LoopField)) {
                    ; Not a modifier, found scancode
                    _key .= Format("sc{:x}", _code)
                } else {
                    ; Don't convert
                    _key .= A_LoopField
                }
            }
        }
        
        ; Remove previous hotkey if it exists
        if hotkeys.HasKey(_paramName) {
            Hotkey, % hotkeys[_paramName], % "Off"
        }
        ; Register new hotkey
        Hotkey, % _prefix . _key, % _function, % _state
        hotkeys[_paramName] := _prefix . _key
        sequence := _key

        return true

    } catch _ex {
        if !_paramName {
            return false
        }
        
        _ex.what    .= " " _paramName
        _ex.message := "Unable to register hotkey """ . _prefix . sequence . """. " . _ex.message
        _ex.extra   .= " `nBound to " _function "(), state = " _state
        LogException(_ex)

        global Last
        sequence := Last[_paramName]
        return false
    }
}