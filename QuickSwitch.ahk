App := {}
App.Name  := "QuickSwitch"
;@Ahk2Exe-SetProductName %A_PriorLine~.*"(.*)"~$1%
App.Build := "1.9.25"
;@Ahk2Exe-SetVersion %A_PriorLine~.*"(.*)"~$1%
;@Ahk2Exe-Set IsPreRelease, 1
AppSource       := "https://github.com/JoyHak/QuickSwitch"
AppIssueTracker := "https://github.com/JoyHak/QuickSwitch/issues/new?template=bug-report.yaml"
AppDescription  := "Quickly Switch to the folder from any file manager v" App.Build
;@Ahk2Exe-SetDescription %A_PriorLine~.*"(.*)v" App.Build~$1%
;@Ahk2Exe-SetMainIcon Icons\QuickSwitch.ico
;@Ahk2Exe-SetCopyright Rafaello
;@Ahk2Exe-SetCompanyName ToYu studio
;@Ahk2Exe-SetLegalTrademarks GPL-3.0 license

#Requires AutoHotkey v1.1.37.02 Unicode
#Warn
#NoEnv
#Persistent
#SingleInstance force
#KeyHistory 0
ListLines Off
SetBatchLines, -1
SetWinDelay, -1
SetKeyDelay, -1

SetWorkingDir, % A_ScriptDir
CoordMode, % "Menu", % "Screen"
CoordMode, % "Mouse", % "Screen"
FileEncoding, % "UTF-8"

App.Config     := App.Name ".ini"  ; see Lib\Values.ahk for details about config
App.Log        := "Errors.log"     ; file for error dumps and tracing
App.WriteToLog := true
WriteToLog     := false            ; do not write to the file until metadata about the app is written
ErrorsCount    := 0                ; track how many errors occurred in a short period of time
IsDialogClosed := true             ; file dialog is active or (was) closed
DialogProcess  := "Dummy"          ; owner of the file dialog
DialogId       := 0                ; owner handle (window id)
DialogAction   := 0                ; option tied to specific file dialog
EditId         := 0                ; handle (control id) of the "Edit" control in the dialog
PrevDialogId   := 0
PrevDialogProcess := ""

Last := {}

PinnedPaths    := []
FavoritePaths  := []
ManagersPaths  := []
ClipboardPaths := []

#Include <Log>
#Include <String>
#Include <Path>
#Include <Tray>
#Include <Values>

#Include <Process>
#Include <Elevated>
#Include <Windows>

#Include <FileDialogs>
#Include <ManagerMessages>
#Include <ManagerClasses>
#Include <TotalCommander>
#Include <GetPaths>

#Include <SettingsBackend>
#Include <SettingsMouse>
#Include <MenuBackend>
#Include <DarkTheme>
#Include <Fonts>

#Include <SettingsFrontend>
#Include <MenuFrontend>

CloseOtherInstances()
SetDefaultLastValues()
RestoreGlobalValues()

; Force DarkTheme (if needed)
DarkTheme := IsDarkTheme()

if IsFile(App.Config) {
    ReadValues()
    Last.AutoStartup  := AutoStartup  ; ignore AutoStartup
} else {
    App.IsNewUser     := true
    GetMenuFont(MenuFont, MenuFontSize)
    
    Last.MenuFont     := App.SysMenuFont     := MenuFont
    Last.MenuFontSize := App.SysMenuFontSize := MenuFontSize
    Last.AutoStartup  := false  ; force AutoStartup
    WriteValues()
}

WriteToLog := App.WriteToLog && InitLog()
InitTrayMenu()

ValidateTrayIcon("MainIcon", MainIcon)
ValidateKey("PinKey",      PinKey,      "",   "Off",  "Dummy")
ValidateKey("MainKey",     MainKey,     "",   "Off",  "ShowMenu")
ValidateKey("EnforceKey",  EnforceKey,  "$",  "On",   "EnforceShowMenu")

; Execution depends on global variables above
InitAutoStartup()
SetMenuDarkTheme()
InitWelcomeMessage()

OnClipboardChange("GetClipboardPaths", ShowClipboard)
if ShowFavorites
    GetFavoritePaths(FavoritePaths, FavoritesDir)

OnExit("OnExitWrite")

;@Ahk2Exe-IgnoreBegin
ValidateKey("RestartKey",  RestartKey,  "~",  "On",   "RestartApp")
if ShowUiAfterRestart
    ShowSettings()
if ShowAfterRestart
    EnforceShowMenu()
;@Ahk2Exe-IgnoreEnd

SnapshotGlobalValues()

Loop {
    ; Wait for any "Open/Save as" file dialog
    WinWaitActive, % "ahk_class #32770"

    try {
        DialogId := WinGetActive()

        if IsFromSettings {
            GuiEscape()
        }

        SendEnter := Last.SendEnter
        if (IsDialogClosed || DialogId != PrevDialogId) {
            if !IsFileDialog(DialogId, EditId, SendEnter) {
                WinWaitNotActive, % "ahk_id " DialogId
                continue
            }

            DialogProcess := GetWinProcess(DialogId, true)
            DialogTitle   := WinGetTitle(DialogId)
            FingerPrint   := DialogProcess "___" DialogTitle

            /*
            `DialogAction` represents user choice for current dialog:
            autoswitch = 1, black list = -1 or nothing = 0.
            `DialogProcess` key affects all dialogs of this process
            (currently used by Black List).
            */
            if FileDialogs.HasKey(DialogProcess) {
                DialogAction := FileDialogs[DialogProcess]
            } else if FileDialogs.HasKey(FingerPrint) {
                DialogAction := FileDialogs[FingerPrint]
            } else {
                ; Fallback to "Always AutoSwitch" value
                DialogAction := AutoSwitch
            }
        }

        ; Get paths for Menu sections
        if (ShowFavorites && IsDialogClosed)
            GetFavoritePaths(FavoritePaths, FavoritesDir)

        if ShowManagers {
            ; Disable clipboard analysis while file managers transfer data through it
            OnClipboardChange("GetClipboardPaths", false)
            GetPaths(ManagersPaths := []
                   , ListerIndex,    ShowAllDesktops
                   , ActivePaneOnly, ActiveTabOnly, ShowLockedTabs)
        }

        OnClipboardChange("GetClipboardPaths", ShowClipboard)

        ; Force menu re-creation on first hotkey press
        DeleteMenu()

        if (DialogAction = 1) {
            ; Perform AutoSwitch after preparation
            if (AutoSwitchTarget = "MenuStack")
                CreateMenu()  ; create MenuStack

            if IsDialogClosed {
                ; Add delay between actions to prevent accidental dialog closing (issue #77)
                SetWinDelay, 120
                SetKeyDelay, 120
                try ControlFocus, % "SysTreeView321", % "ahk_id " DialogId
                try ControlSend,, % "{end}{space}",   % "ahk_id " EditId
            }

            ; AutoSwitch if all paths are recieved.
            if (%AutoSwitchTarget%.Length())
                SwitchPath(%AutoSwitchTarget%[AutoSwitchIndex][1])

            if IsDialogClosed {
                ; Remove delay
                SetWinDelay, -1
                SetKeyDelay, -1
            }
        }
        IsDialogClosed := false

        ; Turn on registered hotkey
        ValidateKey("MainKey", MainKey,, "On")

        if IsMenuReady() {
            IsFromSettings := false
            ShowMenu()  ; halt main thread
        }

        LogElevatedNames()
        ErrorsCount := 0

    } catch GlobalEx {
        LogException(GlobalEx)

        if (ErrorsCount > 10)
            Terminate("Too many errors occurred in a short period of time.")
    }

    Sleep 200
    WinWaitNotActive, % "ahk_id " DialogId
    ValidateKey("MainKey", MainKey,, "Off")

    ; Clean-up paths from clipboard in the new process
    if (PrevDialogProcess != DialogProcess && PrevDialogProcess)
        ClipboardPaths := []

    PrevDialogProcess := DialogProcess
    PrevDialogId   := DialogId
    IsDialogClosed := !IsWindow(DialogId)

}   ; End of main loop


Terminate("An error occurred while waiting for the file dialog to appear.")

;@Ahk2Exe-IgnoreBegin Alt + Tilde ~ (or backtick `)
!sc029::
    if ShowOpenDialog {
        SendEvent ^!o
        return
    } else if ShowSaveAsDialog {
        SendEvent ^!s
        return
    }
    EnforceShowMenu()
return
;@Ahk2Exe-IgnoreEnd
