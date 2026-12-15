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

; These parameters are not saved in the INI.
; You can find the meaning of each option in the Main and Lib\SettingsBackend.ahk files
LastTabSettings     :=  1
SelectPathAttempts  :=  3
DialogAction        :=  0
DialogId            :=  0
EditId              :=  0
DialogProcess       :=  "Dummy"
IsDialogClosed      :=  true

FromSettings        :=  false

DeleteDialogs       :=  false
DeletePinned        :=  false
DeleteFavorites     :=  false
DeleteClipboard     :=  false
DeleteKeys          :=  false
NukeSettings        :=  false

; Stores previous value of some global variables
Last := {DialogId: 0, DialogProcess: "", DarkTheme: false}

; Internal data
App  := {VersionStr:  "", IsNewUser: false
       , PinnedPaths: ""
       , SysMenuFont: "", SysMenuFontSize: 0}                    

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
    Last.IconsSize := IconsSize  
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
    
    Last.IconsDir := IconsDir
}

;─────────────────────────────────────────────────────────────────────────────
;
WriteValues() {
;─────────────────────────────────────────────────────────────────────────────
    /*
    Calls validators and writes global variables to INI.

    The boolean (checkbox) values is writed immediately.
    The individual special values are checked before writing.
    */
    global
    
    local _values := "
    (LTrim
    DarkTheme="               DarkTheme               "
    ShowManagers="            ShowManagers            "
    AutoStartup="             AutoStartup             "
    PathNumbers="             PathNumbers             "
    DeleteDuplicates="        DeleteDuplicates        "
    ShowNoSwitch="            ShowNoSwitch            "
    ShowAfterSettings="       ShowAfterSettings       "
    ShowAlways="              ShowAlways              "
    ShowAfterSelect="         ShowAfterSelect         "
    AutoSwitch="              AutoSwitch              "
    AutoSwitchIndex="         AutoSwitchIndex         "
    AutoSwitchTarget="        AutoSwitchTarget        "
    BlackListProcess="        BlackListProcess        "
    SendEnter="               SendEnter               "
    ListerIndex="             ListerIndex             "
    ShowAllDesktops="         ShowAllDesktops         "
    ActivePaneOnly="          ActivePaneOnly          "
    ActiveTabOnly="           ActiveTabOnly           "
    ShowLockedTabs="          ShowLockedTabs          "
    ShowPinned="              ShowPinned              "
    ShowClipboard="           ShowClipboard           "
    ShortPath="               ShortPath               "
    ShortenEnd="              ShortenEnd              "
    ShowDriveLetter="         ShowDriveLetter         "
    ShowFirstSeparator="      ShowFirstSeparator      "
    KeepLargeErrorsLog="      KeepLargeErrorsLog      "
    IconsSize="               IconsSize               "
    MainFontSize="            MainFontSize            "
    DirsCount="               DirsCount               "
    DirNameLength="           DirNameLength           "
    PathLimit="               PathLimit               "
    PathSeparator="           PathSeparator           "
    ShortNameIndicator="      ShortNameIndicator      "
    PinMousePlaceholder="     PinMousePlaceholder     "
    MainMousePlaceholder="    MainMousePlaceholder    "
    EnforceMousePlaceholder=" EnforceMousePlaceholder "
    )"

    _values .= "`n"
    . ValidateKey(      "PinKey",        (PinMousePlaceholder     ? PinMousePlaceholder     : PinKey),      "",  "Off",  "Dummy")  ; Init and dont use this key
    . ValidateKey(      "MainKey",       (MainMousePlaceholder    ? MainMousePlaceholder    : MainKey),     "",  "Off",  "ShowMenu")
    . ValidateKey(      "EnforceKey",    (EnforceMousePlaceholder ? EnforceMousePlaceholder : EnforceKey),  "$", "On",   "EnforceShowMenu")
    . ValidateColor(    "GuiColor",      GuiColor)
    . ValidateColor(    "MenuColor",     MenuColor)
    . ValidateMenuFont(  MenuFont,       MenuFontSize)
    . ValidateFont(     "MainFont",      MainFont)
    . ValidateTrayIcon( "MainIcon",      MainIcon)
    . ValidateDirectory("IconsDir",      IconsDir,      "ShowIcons",     ShowIcons)
    . ValidateDirectory("FavoritesDir",  FavoritesDir,  "ShowFavorites", ShowFavorites)


;@Ahk2Exe-IgnoreBegin
    _values .= "
    (LTrim
    RestartWhere="            RestartWhere            "
    RestartMousePlaceholder=" RestartMousePlaceholder "
    ShowAfterRestart="        ShowAfterRestart        "
    ShowUiAfterRestart="      ShowUiAfterRestart      "
    SaveLastTab="             SaveLastTab             "
    SaveUiPosition="          SaveUiPosition          "
    UiPosX="                  UiPosX                  "
    UiPosY="                  UiPosY                  "
    ShowOpenDialog="          ShowOpenDialog          "
    ShowSaveAsDialog="        ShowSaveAsDialog        "
    )"

    _values .= "`n"
    . ValidateKey(    "RestartKey",     (RestartMousePlaceholder ? RestartMousePlaceholder : RestartKey), "~", "On", "RestartApp")
    . (SaveLastTab ? ("LastTabSettings=" LastTabSettings "`n") : "")
;@Ahk2Exe-IgnoreEnd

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
    Last.SendEnter := SendEnter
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
    _data .= "[Dialogs]`r`n"
    for _dialog, _action in FileDialogs {
        _data .= _dialog "=" _action "`r`n"
    }

    _data .= "[App]`r`nPinnedPaths="
    for _index, _arr in GetUniqPaths(PinnedPaths) {
        if (_index > 1)
            _data .= "|" . _arr[1]
        else
            _data .= _arr[1]
    }

    for _key, _value in App {
        _data .= "`r`n" _key "=" _value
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

ReadValue(_paramName, _section := "Global", _default := "") {
    global INI
    IniRead, _value, % INI, % _section, % _paramName, % _default
    
    if (_value = "ERROR") {
        throw Exception("Parameter """ _paramName """ not found in [" _section "]"
                      , _paramName " read"
                      , GetFileError(INI, A_LastError))
    }
    
    return _value
}

WriteValue(_paramName, _value, _section) {
    global INI
    
    if (_section = "")
        throw Exception("Section cannot be empty")    
    if (_section = "Global")
        throw Exception("The value will be overwritten in WriteValues()")
    
    try {            
        IniWrite, % _value, % INI, % _section, % _paramName
    } catch {        
        throw Exception("Unable to write """ _paramName """ to [" _section "]"
                      , "write " _paramName
                      , GetFileError(INI, A_LastError, true))    
    }
}

;─────────────────────────────────────────────────────────────────────────────
;
ValidateKey(_paramName, _sequence, _prefix := "", _state := "On", _function := "") {
;─────────────────────────────────────────────────────────────────────────────
    /*
    Converts `sequence` to scancodes or internal mouse buttons.
    Replaces modifier names to standard modifiers symbols:  ! ^ + #

    If converted, returns "paramName=key", creates a new key in `hotkeys`.
    Disables old key bound to `function` (if any) and removes it from `hotkeys`.
    If key is incorrect, reads it from INI
    */
    static hotkeys := {}

    try {
        if !_sequence {
            if hotkeys.HasKey(_paramName) {
                ; Unregister hotkey
                Hotkey, % hotkeys[_paramName], % "Off"
                hotkeys.Delete(_paramName)
            }
            return _paramName "=`n"
        }

        ; Early return: set state for existing hotkey
        if (!_function && hotkeys.HasKey(_paramName)) {
            Hotkey, % hotkeys[_paramName], % _state
            return ""
        }

        if (_sequence ~= "i)sc[a-f0-9]+") {
            ; Already converted to Scan Code
            _key := _sequence
        } else if (GetMouseList("isMouse", _sequence)) {
            ; Convert mouse button from friendly to internal name
            _key := GetMouseList("convertMouse", _sequence)
        } else if (GetMouseList("isSpecial", _sequence)) {
            ; Don't convert, use hook
            _key    := _sequence
            _prefix := "$"
        } else {
            ; Convert sequence to Scan Code
            _key := ""
            Loop, parse, _sequence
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

        if !_paramName {
            return ""
        }
        return _paramName "=" _key "`n"

    } catch _ex {
        if !_paramName {
            return ""
        }
        
        _ex.what    .= " " _paramName
        _ex.message := "Unable to register hotkey """ . _prefix . _sequence . """. " . _ex.message
        _ex.extra   .= " `nBound to " _function "(), state = " _state
        LogException(_ex)

        ; Return value from config
        _default := ReadValue(_paramName, , A_Space)
        return _paramName "=" _default "`n"
    }
}