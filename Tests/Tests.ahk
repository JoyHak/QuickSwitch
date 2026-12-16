App := {}
App.Name  := "QuickSwitch"
;@Ahk2Exe-SetProductName %A_PriorLine~.*"(.*)"~$1%
App.Build := "1.9.25"
;@Ahk2Exe-SetVersion %A_PriorLine~.*"(.*)"~$1%
;@Ahk2Exe-SetInternalName Tester

Menu, Tray, Icon , % "..\Icons\Dopus.ico"
;@Ahk2Exe-SetMainIcon ..\Icons\Dopus.ico
;@Ahk2Exe-SetCopyright Rafaello
;@Ahk2Exe-SetCompanyName ToYu studio
;@Ahk2Exe-SetLegalTrademarks GPL-3.0 license

;@Ahk2Exe-Set IsSpecialBuild, 1
;@Ahk2Exe-Base C:\Program Files\AutoHotkey\AutoHotkeyU64.exe
;@Ahk2Exe-ConsoleApp

#Requires AutoHotkey v1.1.37.02 Unicode
#NoEnv
#SingleInstance Ignore
#ErrorStdOut
#Warn All, StdOut

SetBatchLines, -1
SetWorkingDir, % A_ScriptDir "\.."

TestTempDir     := A_ScriptDir "\Temp"
App.Log         := TestTempDir "\Tests.log"
App.WriteToLog  := true
WriteToLog      := true
App.Config      := TestTempDir "\QuickSwitch.ini"
AppDescription  := "QuickSwitch tester"
AppSource       := "https://github.com/JoyHak/QuickSwitch"
AppIssueTracker := AppSource "/issues"
IconsDir        := A_WorkingDir "\Icons"

IsDialogClosed  := true   
DialogProcess   := "Dummy"
DialogId        := 0      
DialogAction    := 0      
EditId          := 0      
PrevDialogId    := 0
PrevDialogProcess := ""

FileCopy, % A_WorkingDir "\QuickSwitch.ini", % App.Config

ErrorsCount  := 0
TestCount    := 0
TestFailures := 0
TestName     := ""

Last := {}
Last.DarkTheme := false

PinnedPaths    := []
FavoritePaths  := []
ManagersPaths  := []
ClipboardPaths := []

; Keep this include order aligned with QuickSwitch.ahk. The main script is
; intentionally excluded because it starts the resident application loop.
#Include %A_ScriptDir%\..\Lib\Log.ahk
#Include %A_ScriptDir%\..\Lib\String.ahk
#Include %A_ScriptDir%\..\Lib\Path.ahk
#Include %A_ScriptDir%\..\Lib\Tray.ahk
#Include %A_ScriptDir%\..\Lib\Values.ahk

#Include %A_ScriptDir%\..\Lib\Process.ahk
#Include %A_ScriptDir%\..\Lib\Elevated.ahk
#Include %A_ScriptDir%\..\Lib\Windows.ahk

#Include %A_ScriptDir%\..\Lib\FileDialogs.ahk
#Include %A_ScriptDir%\..\Lib\ManagerMessages.ahk
#Include %A_ScriptDir%\..\Lib\ManagerClasses.ahk
#Include %A_ScriptDir%\..\Lib\TotalCommander.ahk
#Include %A_ScriptDir%\..\Lib\GetPaths.ahk

#Include %A_ScriptDir%\..\Lib\SettingsBackend.ahk
#Include %A_ScriptDir%\..\Lib\SettingsMouse.ahk
#Include %A_ScriptDir%\..\Lib\MenuBackend.ahk
#Include %A_ScriptDir%\..\Lib\DarkTheme.ahk
#Include %A_ScriptDir%\..\Lib\Fonts.ahk

#Include %A_ScriptDir%\..\Lib\SettingsFrontend.ahk
#Include %A_ScriptDir%\..\Lib\MenuFrontend.ahk

; ── Main ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

if FileExist(TestTempDir) {
    FileRecycle, % TestTempDir
}

FileCreateDir, % TestTempDir

RunTest("portable helpers", Func("TestPortableHelpers"))
RunTest("default settings", Func("TestDefaultValues"))
RunTest("Total Commander tab parser", Func("TestTotalTabsParser"))
RunTest("Config persistence", Func("TestIniPersistence"))
RunTest("Total Commander user command", Func("TestTotalUserCommand"))
RunTest("Total Commander and elevation configuration", Func("TestExternalConfiguration"))
RunTest("filesystem and ByRef outputs", Func("TestFilesystemAndByRef"))
RunTest("clipboard and favorite paths", Func("TestPathSources"))
RunTest("hotkey validation", Func("TestHotkeyValidation"))
RunTest("logging", Func("TestLogging"))
RunTest("native window and process helpers", Func("TestWindowHelpers"))
RunTest("file dialog controls", Func("TestFileDialogControls"))
RunTest("settings GUI", Func("TestSettingsGui"))
RunTest("settings GUI callbacks", Func("TestSettingsCallbacks"))
RunTest("settings save and validators", Func("TestSaveSettings"))
RunTest("context and tray menus", Func("TestMenus"))
GuiEscape()

if TestFailures {
    Print(Red("`n" TestCount " tests, " TestFailures " failures."))
    ExitApp, 1
} else {
    Print(Green("`nAll " TestCount " tests are passed."))
    ExitApp, 1
}

; ── Tests ────────────────────────────────────────────────────────────────────────────────────────────────────────────

TestPortableHelpers() {
    global TestTempDir
    global ShortenEnd, DirsCount, DirNameLength, ShowDriveLetter
    global ShowFirstSeparator, PathSeparator, ShortNameIndicator

    SetDefaultLastValues()
    RestoreGlobalValues()

    AssertEqual(ToBGR(0x123456), 0x563412, "ToBGR swaps red and blue")
    AssertEqual(ToHEX("123abc"), 0x123ABC, "ToHEX parses a hexadecimal color")
    AssertEqual(ToHexString(0xABC), "000abc", "ToHexString pads to six digits")

    AssertEqual(DarkenColor(0x102030, 0.5), 0x181008, "DarkenColor scales RGB channels")
    AssertEqual(InvertColor(0x000000), 0xFFFFFF, "InvertColor produces readable gray for black")
    AssertEqual(InvertColor(0xFFFFFF), 0x282828, "InvertColor produces readable gray for white")

    AssertEqual(GetMouseList("convertMouse", "Ctrl+Shift+Right"), "^+RButton"
        , "GetMouseList converts friendly mouse shortcuts")

    AssertEqual(GetMouseList("isSpecial", "Tab"), true, "GetMouseList identifies special keys")

    _paths := [["C:\one", "Pin"], ["D:\two", "Clipboard"], ["C:\one", "Favorite"]]
    _unique := GetUniqPaths(_paths)
    AssertEqual(_unique.Length(), 2, "GetUniqPaths removes duplicate paths")
    AssertEqual(_unique[1][2], "Pin", "GetUniqPaths keeps the first path metadata")

    _root := "C:\"
    AssertEqual(GetShortPath(_root), "C:\", "GetShortPath preserves a drive root")

    _expected := Format("{:L}", RTrim(A_Temp "\QuickSwitch", "\/."))
    AssertEqual(NormalizePath("%A_Temp%/QuickSwitch/"), _expected
        , "NormalizePath expands variables and normalizes separators")

    _color := "abc123"
    AssertEqual(ValidateColor("GuiColor", _color), true
        , "ValidateColor accepts a six-digit hexadecimal color")
    AssertEqual(_color, "abc123", "ValidateColor leaves a valid ByRef color unchanged")

    _directory := Chr(34) . TestTempDir . "/." . Chr(34)
    _associated := true
    _result := ValidateDirectory("FavoritesDir", _directory, _associated)

    AssertEqual(_directory, TestTempDir, "ValidateDirectory retains an existing directory")
    AssertEqual(_associated, true, "ValidateDirectory retains its associated option")
    AssertEqual(_result, true, "ValidateDirectory accepts valid path and associated value")

    _shortPath := "C:\AlphaLongName\BetaLongName\GammaLongName\file.txt"
    ShortenEnd := false
    DirsCount := 2
    DirNameLength := 4
    ShowDriveLetter := true
    ShowFirstSeparator := true
    PathSeparator := "/"
    ShortNameIndicator := "~"
    AssertEqual(GetShortPath(_shortPath), "C:~/Gamm~/file~"
        , "GetShortPath shortens the end of long paths")

    ShortenEnd := true
    AssertEqual(GetShortPath(_shortPath), "C:/Alph~/Beta~"
        , "GetShortPath can shorten from the beginning")

    AssertEqual(GetFullPath("C:\Path\..\Icons"), "C:\Icons"
        , "GetFullPath resolves relative parent directory")
    AssertEqual(GetFullPath(".\Temp"), A_WorkingDir "\Temp"
        , "GetFullPath resolves relative child directory")
    
    AssertEqual(GetResolvedPath(".\Temp`t"), A_WorkingDir "\Temp"
        , "GetResolvedPath resolves relative child directory")        
    AssertEqual(GetResolvedPath("%A_Temp%\Temp"), A_Temp "\Temp"
        , "GetResolvedPath resolves path with variables")
    AssertEqual(GetResolvedPath("\\192.0.0.0\Folder`t"), "\\192.0.0.0\Folder"
        , "GetResolvedPath preserves UNC prefix")

    Assert(IsFile(A_WorkingDir "\Errors.log"), "IsFile recognizes an existing file")
    Assert(!IsFile(TestTempDir "\missing.log"), "IsFile rejects a missing file")
    Assert(IsPath(TestTempDir), "IsPath recognizes an existing path")
    Assert(!IsPath(TestTempDir "\missing"), "IsPath rejects a missing path")

    _emptyColor := ""
    AssertEqual(ValidateColor("EmptyColor", _emptyColor), false
        , "ValidateColor returns on empty color")
    _invalidColor := "not-a-color"
    AssertEqual(ValidateColor("", _invalidColor), false
        , "ValidateColor without a parameter ignores invalid input")
    AssertEqual(_invalidColor, "not-a-color", "ValidateColor preserves ignored invalid input")

    _emptyFont := ""
    AssertEqual(ValidateFont("", _emptyFont), false
        , "ValidateFont returns on empty font")
}

TestDefaultValues() {
    global
    
    SetDefaultLastValues()
    RestoreGlobalValues()
    
    AssertEqual(ShowManagers, true, "SetDefaultValues enables manager paths")
    AssertEqual(PathLimit, 9, "SetDefaultValues sets the displayed path limit")
    AssertEqual(DirsCount, 3, "SetDefaultValues sets the short-path directory count")
    AssertEqual(PathSeparator, "\", "SetDefaultValues selects a path separator")
    AssertEqual(PinKey, "RButton", "SetDefaultValues selects the pin key")
    AssertEqual(AutoSwitchTarget, "ManagersPaths", "SetDefaultValues selects the autoswitch source")
}

TestByteHelpers() {
    VarSetCapacity(_bytes, 16, 0)
    _length := StrPut("a=b", &_bytes, 4, "UTF-8")

    AssertEqual(FindChar(_bytes, Chr(61), 0, _length), 1, "FindByte locates a byte in its range")
    AssertEqual(FindChar(_bytes, Chr(120), 0, _length), -1, "FindByte returns -1 when absent")
    AssertEqual(FindChar(_bytes, Chr(97), 1, _length), -1, "FindByte honors its start offset")

    Assert(IsByte(_bytes, 97), "IsByte reads a byte at the default offset")
    Assert(!IsByte(_bytes, 98), "IsByte rejects a different byte")
    Assert(IsChar(_bytes, Chr(97)), "IsByte reads a byte at the default offset")
    Assert(!IsChar(_bytes, Chr(98)), "IsByte rejects a different byte")

    AssertEqual(ParseString(_bytes, 0, 3), "a=b", "ParseString decodes UTF-8 bytes")
    AssertEqual(ParseString(_bytes, 3, 3), "", "ParseString handles an empty range")
    VarSetCapacity(_cp1251, 32, 0)

    _cyrillic := Chr(0x041F) . Chr(0x0440) . Chr(0x0438)
        . Chr(0x0432) . Chr(0x0435) . Chr(0x0442)
    _cp1251Length := StrPut(_cyrillic, &_cp1251, 32, "CP1251")
    AssertEqual(ParseString(_cp1251, 0, _cp1251Length), _cyrillic
        , "ParseString falls back to CP1251 for legacy Cyrillic text")

    VarSetCapacity(_bytes, 16, 0)
    _length := StrPut("120", &_bytes, 4, "UTF-8")
    AssertEqual(ParseUInt(_bytes, 0, _length), 120, "ParseUInt decodes UTF-8 numbers")

    VarSetCapacity(_fontLog, 92, 0)
    StrPut("Test Typeface", &_fontLog + 28, 32, "UTF-16")
    _fonts := {}
    _fontsPtr := Object(_fonts)

    AssertEqual(EnumFontFamilies(&_fontLog, 0, 0, _fontsPtr), 1
        , "EnumFontFamilies continues enumeration")
    Assert(_fonts.HasKey("Test Typeface"), "EnumFontFamilies stores a face name")

    StrPut("@Vertical Typeface", &_fontLog + 28, 32, "UTF-16")
    EnumFontFamilies(&_fontLog, 0, 0, _fontsPtr)
    Assert(!_fonts.HasKey("@Vertical Typeface"), "EnumFontFamilies skips vertical font faces")

    ObjRelease(_fontsPtr)

    VarSetCapacity(_record, 104, 0)
    VarSetCapacity(_logFont, 92, 0)
    NumPut(82, _record, 0, "UInt")
    NumPut(0x12345678, _record, 12, "UInt")

    AssertEqual(EnumMetafileFont(0, 0, &_record, 0, &_logFont), 1
        , "EnumMetafileFont continues enumeration")
    AssertEqual(NumGet(_logFont, 0, "UInt"), 0x12345678
        , "EnumMetafileFont copies the font record")
}

TestTotalTabsParser() {
    global TestTempDir
    _tabsFile := TestTempDir "\tabs.tab"

    FileAppend, % "
    (LTrim
        [activetabs]
        0_path=C:\first\
        1_path=C:\active\
        activetab=1
        [inactivetabs]
        0_path=D:\other\
        activetab=1
    )", % _tabsFile, % "UTF-8-RAW"

    _paths := []
    _count := ParseTotalTabs(_tabsFile, _paths)
    AssertEqual(_count, 3, "ParseTotalTabs returns all paths")
    AssertEqual(_paths.Length(), 3, "ParseTotalTabs appends all paths")
    AssertEqual(_paths[1][1], "C:\active", "ParseTotalTabs moves the active tab first")
    AssertEqual(_paths[2][1], "C:\first", "ParseTotalTabs retains the other active-pane tab")
    AssertEqual(_paths[3][1], "D:\other", "ParseTotalTabs includes the inactive pane")
    AssertEqual(_paths[1][2], "TotalCmd", "ParseTotalTabs marks the source")

    _paths := []
    _count := ParseTotalTabs(_tabsFile, _paths, true)
    AssertEqual(_count, 2, "ParseTotalTabs limits results to the active pane")
    AssertEqual(_paths.Length(), 2, "Active-pane parsing does not include inactive tabs")

    _paths := []
    _count := ParseTotalTabs(_tabsFile, _paths, false, true)
    AssertEqual(_count, 1, "ParseTotalTabs returns one active tab in active-tab mode")
    AssertEqual(_paths[1][1], "C:\active", "Active-tab mode returns the selected tab")

    _lockedFile := TestTempDir "\locked.tab"
    FileAppend, % "
    (LTrim
        [activetabs]
        activetab=1
        0_path=C:\locked
        0_options=0|0|0|0|0|1|0|0|0|0
        1_path=C:\active
        1_options=0|0|0|0|0|0|0|0|0|0
    )", % _lockedFile, % "UTF-8-RAW"

    _paths := []
    _count := ParseTotalTabs(_lockedFile, _paths)
    AssertEqual(_count, 1, "ParseTotalTabs omits locked tabs by default")
    AssertEqual(_paths[1][1], "C:\active", "ParseTotalTabs keeps active tab after removing a locked tab")

    _paths := []
    _count := ParseTotalTabs(_lockedFile, _paths, false, false, true)
    AssertEqual(_count, 2, "ParseTotalTabs includes locked tabs when requested")
    AssertEqual(_paths[1][1], "C:\active", "Locked-tab mode still puts active tab first")

    _error := ""
    try {
        _missingFile := TestTempDir "\missing.tab"
        ParseTotalTabs(_missingFile, _paths := [])
    } catch _ex {
        _error := _ex.what
    }
    AssertEqual(_error, "FileOpen", "ParseTotalTabs reports a missing tabs file")

    _badDir := TestTempDir "\does-not-exist"
    _badFile := _badDir "\tabs.tab"
    _error := ""
    try {
        WaitForTabs(_badDir, _badFile, 1)
    } catch _ex {
        _error := _ex.what
    }
    AssertEqual(_error, "TotalCmd tabs", "WaitForTabs reports a missing tabs directory")
}

TestIniPersistence() {
    global App, TestTempDir, SendEnter, Last, PinnedPaths, FileDialogs

    PinnedPaths := [["C:\one", "Pin"], ["D:\two", "Pin"], ["C:\one", "Pin"]]
    FileDialogs := {"explorer.exe": 1, "notepad.exe___Open": -1}
    App.Build   := "1.0.0"
    App.Name    := "Tester"
    
    Last := {}
    SetDefaultLastValues()
    Last.DirsCount      := 128
    Last.DefaultColor   := "505050"
    Last.DarkColor      := "303030"  
    Expect := Last.Clone()
    RestoreGlobalValues()
    
    WriteValues()
    OnExitWrite()
    PinnedPaths := []
    FileDialogs := {}
    Last := {}
    App.Build   := "unset"
    App.Name    := "unset"
    
    AssertEqual(ReadValue("PinnedPaths", "App", A_Space), "C:\one|D:\two", "OnExitWrite writes without dulicates")
    AssertEqual(ReadValue("explorer.exe", "Dialogs", A_Space), "1", "OnExitWrite writes dialogs")
    
    ReadValues()
    
    AssertEqual(PinnedPaths.length(), 2, "ReadValues reads all pinned paths")
    AssertEqual(PinnedPaths[1][1], "C:\one", "Pinned paths preserve their order")
    AssertEqual(PinnedPaths[2][1], "D:\two", "Pinned paths are deduplicated")
    AssertEqual(FileDialogs["explorer.exe"], "1", "ReadDialogs restores autoswitch rules")
    AssertEqual(App.Build, "1.0.0", "Build was restored from config")
    AssertEqual(App.Name, "Tester", "Name was restored from config")
    AssertEqual(FileDialogs["notepad.exe___Open"], "-1", "ReadDialogs restores blacklist rules")
    
    
    SetDefaultLastValues()
    RestoreGlobalValues()
    for _key, _value in Expect {
        %_key% := _value
        AssertEqual(%_key%, _value, _key " was restored from config")
    }    
    
}

TestExternalConfiguration() {
    global TestTempDir, Last, ElevatedApps
    _ini := TestTempDir "\total.ini"
    IniWrite, 4, % _ini, % "Configuration", % "UseIniInProgramDir"
    Assert(UseIniInProgramDir(_ini), "UseIniInProgramDir recognizes the program-directory flag")

    IniWrite, 0, % _ini, % "Configuration", % "UseIniInProgramDir"
    Assert(!UseIniInProgramDir(_ini), "UseIniInProgramDir rejects a cleared flag")

    Last.MenuFont := "Tahoma"
    Last.MenuFontSize := 12
    AssertEqual(ValidateMenuFont("Tahoma", 12), false
        , "ValidateMenuFont preserves an unchanged font without prompting")

    _pid := DllCall("GetCurrentProcessId", "UInt")
    _commandLine := GetCommandLine(_pid)
    Assert(InStr(_commandLine, A_ScriptFullPath), "GetCommandLine reads the current test process")
    AssertEqual(GetTotalLaunchIni(_pid), ""
        , "GetTotalLaunchIni returns empty when no /i launch argument is present")

    _registeredIni := GetTotalRegistryIni()
    if _registeredIni
        AssertEqual(NormalizePath(_registeredIni), _registeredIni
            , "GetTotalRegistryIni normalizes a registered configuration path")

    ElevatedApps := {updated: false}
    AssertEqual(LogElevatedNames(true), "", "LogElevatedNames skips an unchanged process list")

    _added := AddElevatedName(_pid)
    AssertEqual(_added, !A_IsAdmin, "AddElevatedName ignores requests when already elevated")
    AssertEqual(_pid, DllCall("GetCurrentProcessId", "UInt")
        , "AddElevatedName preserves its process ID argument")

    _expectedElevated := false
    if (!A_IsAdmin && ElevatedApps.HasKey(_pid))
        _expectedElevated := ElevatedApps[_pid].elevated

    AssertEqual(IsAppElevated(_pid), _expectedElevated
        , "IsAppElevated consults the cached process status")
}

TestTotalUserCommand() {
    global TestTempDir
    _ini := TestTempDir "\usercmd.ini"
    _name := "EM_QuickSwitch_Test"
    _command := "SaveTabs2"
    _param := "C:\tabs.tab"
    Assert(CreateTotalUserCmd(_ini, _name, _command, _param)
        , "CreateTotalUserCmd creates a missing user command")
    Assert(!CreateTotalUserCmd(_ini, _name, _command, _param)
        , "CreateTotalUserCmd refuses to replace an existing command")
    FileRead, _contents, % _ini
    Assert(InStr(_contents, "SaveTabs2"), "Created user command includes its command")
    Assert(InStr(_contents, "param=" _param), "Created user command includes its parameter")
}

TestFilesystemAndByRef() {
    global TestTempDir, App, Last
    _path := TestTempDir "\sample.txt"
    FileAppend, % "sample content`nsecond line", % _path
    Assert(IsFile(_path), "IsFile recognizes an existing file")

    _expanded := ExpandVariables("%A_Temp%\QuickSwitch-test")
    AssertEqual(_expanded, A_Temp "\QuickSwitch-test"
        , "ExpandVariables resolves built-in variables")

    _envName := "QUICKSWITCH_TEST_VALUE"
    EnvSet, % _envName, % TestTempDir
    _envPath := ExpandVariables("%QUICKSWITCH_TEST_VALUE%\child")
    AssertEqual(_envPath, TestTempDir "\child", "ExpandVariables resolves environment variables")

    _missingDir := TestTempDir "\not-present\deeper"
    _defaultDir := TestTempDir
    _associated := true
    
    Last.FavoritesDir := _defaultDir
    _result := ValidateDirectory("FavoritesDir", _missingDir, _associated)
    AssertEqual(_missingDir, _defaultDir, "ValidateDirectory falls back to a configured directory")

    _emptyPath := " " . Chr(34)
    _associated := true
    _result := ValidateDirectory("", _emptyPath, _associated)
    AssertEqual(_emptyPath, "", "ValidateDirectory trims an empty ByRef path")
    AssertEqual(_result, false, "ValidateDirectory returns on invalid path")

    _key := "sc1F"
    AssertEqual(ValidateKey("TestHotkey", _key, "", "Off", "TestNoop")
        , true, "ValidateKey registers an explicit scan code")

    _key := "sc20"
    AssertEqual(ValidateKey("TestHotkey", _key, "", "Off", "TestNoop")
        , true, "ValidateKey replaces a previously registered key")
    AssertEqual(ValidateKey("TestHotkey", "", "", "Off", "TestNoop")
        , false, "ValidateKey unregisters a key for an empty sequence")

    _font := "font-that-does-not-exist"
    AssertEqual(ValidateFont("", _font), false, "ValidateFont ignores invalid input without a setting")
    AssertEqual(_font, "font-that-does-not-exist", "ValidateFont preserves ignored invalid input")
}

TestNoop() {
    ; Why are you reading through this?..
    return
}

TestTotalCommandHandler(_wParam, _lParam, _message, _window) {
    global TestTempDir
    A_Clipboard := TestTempDir
    return 1
}

TestPathSources() {
    global TestTempDir, ClipboardPaths
    _savedClipboard := ClipboardAll
    _error := ""
    ClipboardPaths := []
    A_Clipboard := TestTempDir "`n" TestTempDir "\missing"
    GetClipboardPaths(1)
    AssertEqual(ClipboardPaths.Length(), 1, "GetClipboardPaths adds existing clipboard directories")
    AssertEqual(ClipboardPaths[1][1], TestTempDir, "GetClipboardPaths stores the valid directory")
    GetClipboardPaths(0)
    AssertEqual(ClipboardPaths.Length(), 1, "GetClipboardPaths ignores non-text clipboard notifications")

    A_Clipboard := _savedClipboard

    _favoritesDir := TestTempDir "\favorites"
    FileCreateDir, % _favoritesDir
    FileCreateShortcut, % TestTempDir, % _favoritesDir "\sample.lnk", % TestTempDir,, % "sample favorite"

    _favorites := [["old entry", "Favorite"]]
    _count := GetFavoritePaths(_favorites, _favoritesDir)
    AssertEqual(_count, 1, "GetFavoritePaths returns the number of shortcuts")
    AssertEqual(_favorites.Length(), 1, "GetFavoritePaths replaces the previous ByRef array")
    AssertEqual(_favorites[1][1], TestTempDir, "GetFavoritePaths reads a shortcut target")
    AssertEqual(_favorites[1][2], "Favorite", "GetFavoritePaths supplies the default icon")
    AssertEqual(_favorites[1][4], "sample favorite", "GetFavoritePaths uses the shortcut description")
    AssertEqual(_favoritesDir, TestTempDir "\favorites", "GetFavoritePaths preserves its directory argument")

    _unchanged := _favorites[1][1]
    _count := GetFavoritePaths(_favorites, _favoritesDir)
    AssertEqual(_count, 0, "GetFavoritePaths skips an unchanged directory")
    AssertEqual(_favorites[1][1], _unchanged, "GetFavoritePaths preserves paths when cached")
}

TestHotkeyValidation() {
    AssertEqual(GetMouseList("pinList"), "Tab|Capslock|LWin|Space|Middle|Backward|Forward|Right"
        , "GetMouseList returns pin-selectable keys")
    Assert(InStr(GetMouseList("mouseList"), "Ctrl+Left")
        , "GetMouseList includes modifier and mouse combinations")
    Assert(GetMouseList("isMouse", "RButton"), "GetMouseList recognizes internal mouse keys")
    Assert(!GetMouseList("isSpecial", "Escape"), "GetMouseList rejects unlisted special keys")
    AssertEqual(GetMouseList("unknown"), "", "GetMouseList returns empty for unknown actions")
}

TestLogging() {
    global ErrorsCount
    global App, AppSource, AppIssueTracker, TestTempDir

    ErrorsCount := 0
    LogInfo("test info entry", true)
    LogDebug("test debug entry")  ; debug comment
    LogError("test error entry", "test", "details", true)
    AssertEqual(ErrorsCount, 1, "LogError counts errors")

    FileRead, _log, % App.Log
    Assert(InStr(_log, "test info entry"), "LogInfo writes to the configured log")
    Assert(InStr(_log, "test debug entry"), "LogDebug writes to the configured log")
    Assert(InStr(_log, "test error entry"), "LogError writes exception details")

    Assert(Timer(1) >= 0, "Timer starts a performance interval")
    Sleep, 5
    Assert(Timer() >= 0, "Timer returns a non-negative elapsed duration")

    _initLog := TestTempDir "\init.log"
    _previousLog := App.Log
    _initError := ""
    App.Log := _initLog
    InitLog()
    Assert(IsFile(_initLog), "InitLog creates and initializes its log file")

    App.Log := _previousLog
    FileDelete, % _initLog
}

TestWindowHelpers() {
    global ElevatedApps
    _pid := DllCall("GetCurrentProcessId", "UInt")
    AssertEqual(ProcessExist(_pid), _pid, "ProcessExist finds the current process")
    Assert(GetParentProcessId(_pid) >= 0, "GetParentProcessId returns a process ID")

    _isElevated := IsProcessElevated(_pid)
    Assert(_isElevated = true || _isElevated = false, "IsProcessElevated returns a boolean")

    _invalidPid := 0xFFFFFFFF
    AssertEqual(GetParentProcessId(_invalidPid), 0, "GetParentProcessId returns zero for a missing process")
    ElevatedApps := {updated: false}
    AssertEqual(LogElevatedNames(true), "", "LogElevatedNames returns early when no update is pending")
}

TestFileDialogControls() {
    global TestTempDir, TestDialogEdit
    Gui, New, +HwndTestDialogHwnd
    Gui, Add, Edit, hwndTestEditHwnd vTestDialogEdit, original.txt
    Gui, Add, Button, hwndTestButtonHwnd, Browse
    Gui, Add, TreeView, hwndTestTreeHwnd
    Gui, Show, ,  test dialog

    _error := ""
    try {
        _editId := TestEditHwnd
        _path := TestTempDir
        Assert(FillDialog(_editId, _path), "FillDialog updates an edit control")
        AssertEqual(_editId, TestEditHwnd, "FillDialog preserves its edit-handle argument")

        ControlGetText, _text,, % "ahk_id " TestEditHwnd
        AssertEqual(_text, TestTempDir, "FillDialog writes the requested path")

        _invalidEdit := 0
        _result := 0
        _err := ""
        try {
            _result := FillDialog(_invalidEdit, _path)
        } catch _ex {
            _err := _ex.Message
        }
        Assert(_err && !_result, "FillDialog fails for an invalid control")

        _dialogId := TestDialogHwnd
        _detectedEdit := 0
        _sendEnter := false

        Assert(IsFileDialog(_dialogId, _detectedEdit, _sendEnter)
            , "IsFileDialog recognizes a dialog with a tree view")
        AssertEqual(_dialogId, TestDialogHwnd, "IsFileDialog preserves its window-handle argument")
        AssertEqual(_detectedEdit, TestEditHwnd, "IsFileDialog returns the edit control handle by reference")
        AssertEqual(_sendEnter, false, "IsFileDialog does not force Enter for a tree-view dialog")
        Assert(IsWindow(_dialogId), "IsWindow recognizes the test GUI")

        _invalidWindow := 0
        Assert(!IsWindow(_invalidWindow), "IsWindow rejects a null handle")
        AssertEqual(GetProcessId(_dialogId), DllCall("GetCurrentProcessId", "UInt")
            , "GetProcessId resolves the GUI owner")

        _pid := DllCall("GetCurrentProcessId", "UInt")
        Assert(GetWindowLong(_dialogId) != 0, "GetWindowLong reads the GUI style")

        _style := GetWindowLong(_dialogId)
        SetWindowLong(_dialogId, -16, _style)
        AssertEqual(GetWindowLong(_dialogId), _style, "SetWindowLong preserves the GUI style")
        Assert(WinMoveBottom(_dialogId), "WinMoveBottom accepts a valid GUI handle")
    } catch _ex {
        GuiEscape()
        throw _ex
    }
    GuiEscape()
}

TestSettingsGui() {
    global

    SetDefaultLastValues()
    RestoreGlobalValues()
    
    DarkTheme := false
    GuiColor := ""
    MenuColor := ""
    ShowIcons := false
    ShowPinned := false
    ShowFavorites := false
    ShowClipboard := false
    IsDialogClosed := true

    local _settingsId
    if !(_settingsId := WinExist("Settings ahk_class AutoHotkeyGUI"))
        ShowSettings()
    else
        WinActivate, % "ahk_id " _settingsId

    local _settingsId := WinExist("Settings ahk_class AutoHotkeyGUI")
    Assert(_settingsId, "ShowSettings creates its settings window")

    local _position := CalculateGuiPosition(100, 50)
    Assert(RegExMatch(_position, "^x-?\d+(?:\.\d+)? y-?\d+(?:\.\d+)?$")
        , "CalculateGuiPosition returns screen coordinates")

    IsDialogClosed := false
    DialogId := _settingsId
    local _position := CalculateGuiPosition(100, 50)
    Assert(RegExMatch(_position, "^x-?\d+(?:\.\d+)? y-?\d+(?:\.\d+)?$")
        , "CalculateGuiPosition anchors settings to the active dialog")
}

TestSettingsCallbacks() {
    global

    SetDefaultLastValues()
    RestoreGlobalValues()
    DarkTheme := false
    GuiColor := ""
    MenuColor := ""
    ShowIcons := false
    ShowFavorites := false
    ShowPinned := false
    ShowClipboard := false
    IsDialogClosed := true

    local _settingsId
    if !(_settingsId := WinExist("Settings ahk_class AutoHotkeyGUI"))
        ShowSettings()
    else
        WinActivate, % "ahk_id " _settingsId

    GuiControl,, ShowAlways, 1
    ToggleShowAlways()
    Assert(!IsControlEnabled("ShowNoSwitch"), "ToggleShowAlways disables subordinate options")

    GuiControl,, ShowAlways, 0
    ToggleShowAlways()
    Assert(IsControlEnabled("ShowNoSwitch"), "ToggleShowAlways re-enables subordinate options")

    GuiControl, Choose, LastTabSettings, 3
    GuiControl,, ShortPath, 1
    ToggleShortPath()
    Assert(IsControlEnabled("DirsCount"), "ToggleShortPath enables path controls")
    Assert(IsControlVisible("ShortNameIndicator"), "ToggleShortPath shows the indicator field")

    GuiControl, Choose, LastTabSettings, 2
    GuiControl,, ShowIcons, 1
    ToggleIcons()
    Assert(IsControlVisible("IconsDir"), "ToggleIcons shows the icon directory")
    GuiControl,, ShowFavorites, 1
    ToggleFavorites()
    Assert(IsControlVisible("FavoritesDir"), "ToggleFavorites shows the favorites directory")
    GuiControl,, ShowManagers, 0
    ToggleManagersTabs()
    Assert(!IsControlEnabled("ListerIndex"), "ToggleManagersTabs disables manager controls")
    GuiControl,, ShowManagers, 1
    ToggleManagersTabs()
    Assert(IsControlEnabled("ListerIndex"), "ToggleManagersTabs enables manager controls")
    GuiControl,, DarkTheme, 1
    SetSettingsInputColors()

    local _menuColor, _guiColor
    GuiControlGet, _menuColor,, MenuColor
    AssertEqual(_menuColor, DarkColor, "SetSettingsInputColors fills an empty dark menu color")
    GuiControlGet, _guiColor,, GuiColor
    AssertEqual(_guiColor, DarkColor, "SetSettingsInputColors fills an empty dark GUI color")
    GuiControl,, DarkTheme, 0
    SetSettingsInputColors()
    GuiControlGet, _menuColor,, MenuColor
    AssertEqual(_menuColor, DefaultColor, "SetSettingsInputColors restores the default light menu color")

    GuiControl, Choose, LastTabSettings, 4
    InitMouseMode("Main", true)
    Assert(IsControlVisible("MainMousePlaceholder"), "InitMouseMode shows the mouse placeholder")
    Assert(!IsControlVisible("MainKey"), "InitMouseMode hides the keyboard control")

    InitKeybdMode("Main")
    Assert(!IsControlVisible("MainMousePlaceholder"), "InitKeybdMode hides the mouse placeholder")
    Assert(IsControlVisible("MainKey"), "InitKeybdMode shows the keyboard control")

    TogglePinMouse()
    Assert(IsControlVisible("PinMouseListBox"), "TogglePinMouse opens mouse selection")
    TogglePinMouse()
    ToggleMainMouse()
    Assert(IsControlVisible("MainMouseListBox"), "ToggleMainMouse opens mouse selection")
    ToggleMainMouse()
    ToggleEnforceMouse()
    Assert(IsControlVisible("EnforceMouseListBox"), "ToggleEnforceMouse opens mouse selection")

    GuiColor := "123456"
    InitControlsColorsHandlers(true)
    AssertEqual(GuiBackColor, ToBGR(0x123456)
        , "InitControlsColorsHandlers computes the GUI background")
    AssertEqual(ControlsBackColor, DarkenColor(0x123456)
        , "InitControlsColorsHandlers computes the control background")

    Assert(GetSysColor(5) != "", "GetSysColor returns a valid system color")
    Assert(InStr(GetInstalledFonts(), "Tahoma"), "GetInstalledFonts enumerates installed fonts")

    SetDarkTheme(SettingsId)
    Assert(IsWindow(SettingsId), "SetDarkTheme applies to the settings GUI")
    Assert(GetImmersiveDarkMode() = 0 || GetImmersiveDarkMode() = 19 || GetImmersiveDarkMode() = 20
        , "GetImmersiveDarkMode selects a supported attribute")

    AssertEqual(Char("Tahoma", "A", "?"), "A", "Char recognizes an available glyph")

    GuiControl, Choose, LastTabSettings, 2
    GuiControl,, MenuColor, 123456789
    GuiControlGet, _menuColorHwnd, Hwnd, MenuColor

    local _hdc := DllCall("GetDC", "Ptr", _menuColorHwnd, "Ptr")
    OnEditColor(_hdc, _menuColorHwnd)
    DllCall("ReleaseDC", "Ptr", _menuColorHwnd, "Ptr", _hdc)

    GuiControlGet, _clampedColor,, MenuColor
    AssertEqual(_clampedColor, "123456", "OnEditColor clamps long color values")

    local _brush := CreateBrush(0x123456)
    Assert(_brush, "CreateBrush creates a solid brush")
    AssertEqual(CreateBrush(0x123456), _brush, "CreateBrush caches brushes")
    CreateBrush(-1)
}

TestSaveSettings() {
    global
    SetDefaultLastValues()
    RestoreGlobalValues()
    
    local _settingsId
    if !(_settingsId := WinExist("Settings ahk_class AutoHotkeyGUI"))
        ShowSettings()
    else
        WinActivate, % "ahk_id " _settingsId

    GuiControl,, PathLimit, 7
    GuiControl,, AutoSwitchIndex, 1
    GuiControl,, DarkTheme, 1
    GuiControl,, ActivePaneOnly, 1
    GuiControl,, ShowLockedTabs, 1
    GuiControl,, ShowPinned, 1
    GuiControl,, ShowClipboard, 1
    GuiControl,, ShortPath, 1
    GuiControl,, KeepLargeErrorsLog, 1
    SaveSettings()

    AssertEqual(ReadValue("PathLimit"), 7, "PathLimit Int is saved")
    AssertEqual(ReadValue("AutoSwitchIndex"), 1, "AutoSwitchIndex Int is saved")
    AssertEqual(ReadValue("DarkTheme"), true, "DarkTheme Bool is saved")
    AssertEqual(ReadValue("ShowPinned"), true, "ShowPinned Bool is saved")
    AssertEqual(ReadValue("ShowClipboard"), true, "ShowClipboard Bool is saved")
    AssertEqual(ReadValue("ShortPath"), true, "ShortPath Bool is saved")
}

TestMenus() {
    global
    SetDefaultLastValues()
    RestoreGlobalValues()
    ShowPinned := true
    ShowFavorites := false
    ShowManagers := false
    ShowClipboard := false
    ShowIcons := false
    IsDialogClosed := false
    DialogAction := 0
    PinnedPaths := [["C:\one", "Pin"], ["D:\two", "Pin"], ["C:\one", "Favorite"]]
    FavoritePaths := []
    ManagersPaths := []
    ClipboardPaths := []
    PathLimit := 1
    DeleteDuplicates := true

    Assert(CreateMenu(), "CreateMenu succeeds")
    AssertEqual(MenuStack.Length(), 1, "CreateMenu deduplicates and limits its ByRef menu stack")
    AssertEqual(MenuStack[1][1], "C:\one", "CreateMenu preserves the first path")

    local _menu := MenuGetHandle("ContextMenu")
    Assert(_menu, "CreateMenu creates a native menu handle")

    local _itemCount := DllCall("GetMenuItemCount", "Ptr", _menu, "Int")
    Assert(_itemCount >= 5, "Menu contains the path, options and settings items")

    local _paths := [["C:\one", "Pin", 1, "Friendly title"]]
    AddMenuPaths(_paths, Func("TestNoop"))

    local _pathsMenuCount := DllCall("GetMenuItemCount", "Ptr", _menu, "Int")
    Assert(_pathsMenuCount > _itemCount
        , "AddMenuPaths inserts labeled paths")

    local _shortPathBefore := ShortPath
    ShortPath := true
    ShortenEnd := false
    DirsCount := 2
    DirNameLength := 5
    ShowDriveLetter := false
    ShowFirstSeparator := false
    PathSeparator := "\"
    ShortNameIndicator := ".."

    local _beforeItems := DllCall("GetMenuItemCount", "Ptr", _menu, "Int")
    AddMenuTitle("Disabled test item")
    AddMenuOption("Test toggle", "TestNoop", true)
    Assert(DllCall("GetMenuItemCount", "Ptr", _menu, "Int") > _beforeItems
        , "Menu title and option helpers add native items")

    ShortPath := _shortPathBefore
    ShowAlways := true

    Assert(IsMenuReady(), "IsMenuReady is true when the menu always remains open")
    ShowAlways := false
    ShowAfterSettings := false
    IsFromSettings := false
    ShowNoSwitch := true
    DialogAction := 0
    Assert(IsMenuReady(), "IsMenuReady is true when switching is undecided")
    DialogAction := -1
    Assert(!IsMenuReady(), "IsMenuReady is false for a blacklisted dialog")
    ShowAfterSettings := true
    IsFromSettings := true
    Assert(IsMenuReady(), "IsMenuReady is true after returning from settings")
    IsFromSettings := false
    
    Last.IconsDir := IconsDir := A_WorkingDir "\Icons"
    local _icon := LoadIcon(IconsDir "\QuickSwitch.ico")
    Assert(InStr(_icon, ":*"), "LoadIcon returns a native image handle")

    local _iconParts := StrSplit(_icon, ":*")
    if (_iconParts[1] = "HICON")
        DllCall("DestroyIcon", "Ptr", _iconParts[2] + 0)
    else
        DllCall("DeleteObject", "Ptr", _iconParts[2] + 0)

    AssertEqual(CreateIcon(IconsDir "\QuickSwitch.ico")
    , CreateIcon(IconsDir "\QuickSwitch.ico")
    , "CreateIcon caches image handles")

    Menu, ContextMenu, Add, Native icon test, TestNoop
    ShowIcons := true
    AddMenuIcon("Native icon test", "QuickSwitch.ico")
    ShowIcons := false

    _trayIcon := Chr(34) . IconsDir . "/QuickSwitch.ico/" . Chr(34)
    AssertEqual(ValidateTrayIcon("MainIcon", _trayIcon), true
        , "ValidateTrayIcon accepts an existing icon")
    AssertEqual(_trayIcon, IconsDir "\QuickSwitch.ico"
        , "ValidateTrayIcon normalizes icon path")

    _emptyTrayIcon := ""
    AssertEqual(ValidateTrayIcon("MainIcon", _emptyTrayIcon), false
        , "ValidateTrayIcon returns on empty icon")
    ShowIcons := false

    InitTrayMenu()
    _tray := MenuGetHandle("Tray")
    Assert(_tray, "InitTrayMenu creates a native tray menu")
    Assert(DllCall("GetMenuItemCount", "Ptr", _tray, "Int") >= 7
        , "InitTrayMenu adds all application actions")

}

; ── Helpers ──────────────────────────────────────────────────────────────────────────────────────────────────────────

RunTest(_name, _test) {
    global TestCount, TestFailures, TestName
    TestCount++
    try {
        TestName := _name
        _test.Call()
        Print(Cyan("pass " _name))
    } catch _ex {
        TestFailures++
        _msg := Trim("fail " _name " - " _ex.Message, "`n`t- ")

        if !(_ex.What ~= "^(Assert|Test)") {
            _extra := Trim(_ex.What " " _ex.Extra, "`n`t- ")
            _extra := Gray(" (" _extra ")")
        } else {
            _extra := ""
        }

        Print(Crimson(_msg) . _extra)
    }
}

Assert(_condition, _message) {
    global TestName
    if !_condition
        Print(Crimson("fail " TestName " - " _message))
}

AssertEqual(_actual, _expected, _message) {
    global TestName
    if (_actual != _expected)
        Print(Crimson("fail " TestName " - " _message) 
            . Yellow(" (expected: " _expected ", actual: " _actual ")"))
}

Print(_msg) {
    FileAppend, % _msg "`n", *
}

IsControlVisible(_control) {
    GuiControlGet, _hwnd, Hwnd, % _control
    ControlGet, _visible, Visible,,, % "ahk_id " _hwnd
    return _visible
}

IsControlEnabled(_control) {
    GuiControlGet, _hwnd, Hwnd, % _control
    ControlGet, _enabled, Enabled,,, % "ahk_id " _hwnd
    return _enabled
}

WriteValue(_paramName, _value, _section) {
    global App
    
    if (_section = "")
        throw Exception("Section cannot be empty")    
    if (_section = "Global")
        throw Exception("The value will be overwritten in WriteValues()")
    
    try {            
        IniWrite, % _value, % App.Config, % _section, % _paramName
    } catch {        
        throw Exception("Unable to write """ _paramName """ to [" _section "]"
                      , "write " _paramName
                      , GetFileError(App.config, A_LastError, true))    
    }
}
 
ReadValue(_paramName, _section := "Global", _default := "") {
    global App
    IniRead, _value, % App.config, % _section, % _paramName, % _default
    
    if (_value = "ERROR") {
        throw Exception("Parameter """ _paramName """ not found in [" _section "]"
                      , _paramName " read"
                      , GetFileError(App.config, A_LastError))
    }
    
    return _value
}
 

; ── Colors for terminal ──────────────────────────────────────────────────────────────────────────────────────────────

Ansi(_s, _code) {
    return Format("{1}[0;{2}m{3}{1}[0m", Chr(27), _code, _s)
}
black(_s) {
    return Ansi(_s, 30)
}
red(_s) {
    return Ansi(_s, 31)
}
orange(_s) {
    return Ansi(_s, 33)
}
magenta(_s) {
    return Ansi(_s, 35)
}
gray(_s) {
    return Ansi(_s, 90)
}
crimson(_s) {
    return Ansi(_s, 91)
}
green(_s) {
    return Ansi(_s, 92)
}
yellow(_s) {
    return Ansi(_s, 93)
}
blue(_s) {
    return Ansi(_s, 94)
}
purple(_s) {
    return Ansi(_s, 95)
}
cyan(_s) {
    return Ansi(_s, 96)
}