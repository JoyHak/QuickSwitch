/*
Contains all global variables necessary for the application.
Objects are intentionally not used due to their inconsistent behavior on v1.1.

Сontains functions for reading and writing to disk (to the .ini file).
"INI" param must be a path to a write-accessible file with UTF-16 LE BOM encoding:
https://www.autohotkey.com/docs/v1/lib/IniRead.htm

Contains validators that are responsible for parsing and rolling back incorrect values from settings
back to values from the INI; disabling certain options when values are empty.
Validators return a string "paramName=value", which will be written to INI.
It is not recommended to write values directly via IniWrite as they may be incorrect.
*/

LastTabSettings     :=  1
FromSettings        :=  false

; Options from "Reset" tab
DeleteDialogs       :=  false
DeletePinned        :=  false
DeleteFavorites     :=  false
DeleteClipboard     :=  false
DeleteKeys          :=  false
NukeSettings        :=  false

; !!!
DarkTheme           := IsDarkTheme()

_Or(a, b) {
    ; Can be replaced with (a || b) in v2
    return a ? a : b
}

; You can find the meaning of each option in the Lib\SettingsFronted.ahk
SetDefaultValues() {
    /*
    Sets defaults without overwriting existing INI.
    These values are used if:
    - INI settings are invalid;
    - INI doesn't exist (yet);
    - the values must be reset;

    You can find the meaning of each option in Lib\SettingsFrontend.ahk
    */
    global
    
    ShowManagers        :=  true
    AutoStartup         :=  true
    PathNumbers         :=  true
    DeleteDuplicates    :=  true
    ShowIcons           :=  true
    ShowNoSwitch        :=  true
    ShowAfterSettings   :=  true
    SendEnter           :=  true
    
    AutoSwitch          :=  false
    ShowAlways          :=  false
    ShowAfterSelect     :=  false
    BlackListProcess    :=  false

    ActiveListerOnly    :=  false
    ActivePaneOnly      :=  false
    ActiveTabOnly       :=  false
    ShowAllDesktops     :=  false
    ShowLockedTabs      :=  false

    ShowFavorites       :=  false
    ShowPinned          :=  false
    ShowClipboard       :=  false

    ShortPath           :=  false
    ShortenEnd          :=  false
    ShowDriveLetter     :=  false
    ShowFirstSeparator  :=  false
    
    SaveUiPosition      :=  false
    KeepLargeErrorsLog  :=  false
;@Ahk2Exe-IgnoreBegin
    ShowAfterRestart    :=  false
    ShowUiAfterRestart  :=  false
    ShowOpenDialog      :=  false
    ShowSaveAsDialog    :=  false
    SaveLastTab         :=  true
    
    RestartKey   := "^sc1F"  ; Ctrl+S
    RestartWhere := "ahk_exe notepad++.exe"
    UiPosX := UiPosY := 0
;@Ahk2Exe-IgnoreEnd
    
    ; Short path
    DirsCount     := 3
    DirNameLength := 20
    PathLimit     := 9
    PathSeparator := "\"
    ShortNameIndicator := ".."
    
    ; Appearance    
    DarkTheme      := IsDarkTheme()
    
    DefaultColor   := ""
    DarkColor      := "202020"
    LightColor     := "FFFFFF"
    MenuColor      := DarkTheme ? DarkColor : DefaultColor
    GuiColor       := DarkTheme ? DarkColor : DefaultColor
    
    IconsSize      := 25
    MainFontSize   := 10
    MenuFontSize   := 0
    MainFont       := "Tahoma"
    MenuFont       := ""
    
    ListerIndex      := 0
    AutoSwitchIndex  := 1
    AutoSwitchTarget := "ManagersPaths"
    
    ; Hotkeys
    PinMousePlaceholder     := "Right"
    MainMousePlaceholder    := ""
    EnforceMousePlaceholder := "Ctrl+Shift+Win+0"
    RestartMousePlaceholder := ""

    ; Requires validation
    PinKey        := "RButton"
    MainKey       := "^sc10"  ; Ctrl+Q
    EnforceKey    := EnforceMousePlaceholder
    IconsDir      := "Icons"
    FavoritesDir  := "Favorites"
    
    MainIcon     := IconsDir "\QuickSwitch.ico"
    if !IsFile(MainIcon)
        MainIcon := ""
    if !IsPath(IconsDir)
        IconsDir := ""
}

ResetLastValues() {
    global
    
    local _key, _
    for _key, _ in Last {
        Last[_key] := %_key%
    }
}

SetDefaultValues() {
    global
    
    local _key, _value
    for _key, _value in Last {
        %_key% := _value
    }
}

SetDefaultValues() {
    /*
    Sets defaults without overwriting existing INI.
    These values are used if:
    - INI settings are invalid;
    - INI doesn't exist (yet);
    - the values must be reset;

    You can find the meaning of each option in Lib\SettingsFrontend.ahk
    */
    global
    
    ShowManagers        :=  true
    AutoStartup         :=  true
    PathNumbers         :=  true
    DeleteDuplicates    :=  true
    ShowIcons           :=  true
    ShowNoSwitch        :=  true
    ShowAfterSettings   :=  true
    SendEnter           :=  true
    
    AutoSwitch          :=  false
    ShowAlways          :=  false
    ShowAfterSelect     :=  false
    BlackListProcess    :=  false

    ActiveListerOnly    :=  false
    ActivePaneOnly      :=  false
    ActiveTabOnly       :=  false
    ShowAllDesktops     :=  false
    ShowLockedTabs      :=  false

    ShowFavorites       :=  false
    ShowPinned          :=  false
    ShowClipboard       :=  false

    ShortPath           :=  false
    ShortenEnd          :=  false
    ShowDriveLetter     :=  false
    ShowFirstSeparator  :=  false
    
    SaveUiPosition      :=  false
    KeepLargeErrorsLog  :=  false
;@Ahk2Exe-IgnoreBegin
    ShowAfterRestart    :=  false
    ShowUiAfterRestart  :=  false
    ShowOpenDialog      :=  false
    ShowSaveAsDialog    :=  false
    SaveLastTab         :=  true
    
    RestartKey   := "^sc1F"  ; Ctrl+S
    RestartWhere := "ahk_exe notepad++.exe"
    UiPosX := UiPosY := 0
;@Ahk2Exe-IgnoreEnd
    
    ; Short path
    DirsCount     := 3
    DirNameLength := 20
    PathLimit     := 9
    PathSeparator := "\"
    ShortNameIndicator := ".."
    
    ; Appearance    
    DarkTheme      := IsDarkTheme()
    
    DefaultColor   := ""
    DarkColor      := "202020"
    LightColor     := "FFFFFF"
    MenuColor      := DarkTheme ? DarkColor : DefaultColor
    GuiColor       := DarkTheme ? DarkColor : DefaultColor
    
    IconsSize      := 25
    MainFontSize   := 10
    MenuFontSize   := 0
    MainFont       := "Tahoma"
    MenuFont       := ""
    
    ListerIndex      := 0
    AutoSwitchIndex  := 1
    AutoSwitchTarget := "ManagersPaths"
    
    ; Hotkeys
    PinMousePlaceholder     := "Right"
    MainMousePlaceholder    := ""
    EnforceMousePlaceholder := "Ctrl+Shift+Win+0"
    RestartMousePlaceholder := ""

    ; Requires validation
    PinKey        := "RButton"
    MainKey       := "^sc10"  ; Ctrl+Q
    EnforceKey    := EnforceMousePlaceholder
    IconsDir      := "Icons"
    FavoritesDir  := "Favorites"
    
    MainIcon     := IconsDir "\QuickSwitch.ico"
    if !IsFile(MainIcon)
        MainIcon := ""
    if !IsPath(IconsDir)
        IconsDir := ""
}

WriteValues() {
    /*
    Calls validators and writes global variables to INI.

    The boolean (checkbox) values is writed immediately.
    The individual special values are checked before writing.
    */
    global
    
    PinKey     := _Or(PinMousePlaceholder,      PinKey)
    MainKey    := _Or(MainMousePlaceholder,     MainKey)
    EnforceKey := _Or(EnforceMousePlaceholder,  EnforceKey)

    ValidateKey(      "PinKey",        PinKey,      "",  "Off",  "Dummy")  ; Init and dont use this key
    ValidateKey(      "MainKey",       MainKey,     "",  "Off",  "ShowMenu")
    ValidateKey(      "EnforceKey",    EnforceKey,  "$", "On",   "EnforceShowMenu")
    ValidateColor(    "GuiColor",      GuiColor)
    ValidateColor(    "MenuColor",     MenuColor)
    ValidateMenuFont(  MenuFont,       MenuFontSize)
    ValidateFont(     "MainFont",      MainFont)
    ValidateTrayIcon( "MainIcon",      MainIcon)
    ValidateDirectory("IconsDir",      IconsDir,      ShowIcons)
    ValidateDirectory("FavoritesDir",  FavoritesDir,  ShowFavorites)
;@Ahk2Exe-IgnoreBegin
    RestartKey := _Or(RestartMousePlaceholder,  RestartKey)
    ValidateKey(     "RestartKey",     RestartKey,  "~", "On",   "RestartApp")
    
    if (IsSet(SaveLastTab) && !SaveLastTab)
        Last.Delete("LastTabSettings")
;@Ahk2Exe-IgnoreEnd

    local _key, _, _values := ""
    for _key, _ in Last {
        _values .= "`n" _key "=" %_key%
    }

    try {
        IniWrite, % _values, % INI, % "Global"
    } catch {
        LogError("Please create INI with UTF-16 LE BOM encoding manually: '" INI "'"
               , "config"
               , GetFileError(INI, A_LastError, true))
    }
}

ReadValues() {
    ; Reads values from INI and updates global variables
    global

    local _line := "", _section := ""
        , _array, _key, _value, _ex
    
    try {
        App.PinnedPaths := ""
        local _FileEncoding := A_FileEncoding
        FileEncoding, % "UTF-16"

        Loop, Read, % INI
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
                if IsSet(_key)
                    %_key% := _value
            case "app":
                ; Internal data
                if App.HasKey(_key)
                    App[_key] := _value
            case "dialogs":
                ; Options tied to specific file dialogs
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
}

OnExitWrite() {
    global INI, FileDialogs, PinnedPaths, App

    if !(_ini := FileOpen(INI, "rw", "UTF-16"))
        return LogError("Unable to open config"
                    , , GetFileError(INI, A_LastError, true))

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

        return true

    } catch _ex {
        if !_paramName {
            return false
        }
        
        _ex.what    .= " " _paramName
        _ex.message := "Unable to register hotkey """ . _prefix . sequence . """. " . _ex.message
        _ex.extra   .= " `nBound to " _function "(), state = " _state
        LogException(_ex)

        ; Return value from config
        Last.%_paramName%
        return false
    }
}