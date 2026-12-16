; These functions are responsible for Tray menu and it's items behavior.

InitTrayMenu() {
    global MainIcon, AppDescription
    Menu, % "Tray", % "NoStandard"
    Menu, % "Tray", % "DeleteAll"

    AddTrayItem("&Menu",         "EnforceShowMenu",     MainIcon)
    AddTrayItem("&Settings",     "ShowSettings",        "Settings")
    Menu, % "Tray", % "Add"
    AddTrayItem("Repor&t error", "TrayIssueTracker",    "Bug")
    AddTrayItem("&Errors log",   "TrayErrorsLog",       "Bug")
    Menu, % "Tray", % "Add"
    AddTrayItem("&Restart",      "TrayRestart",         "Restart")
    AddTrayItem("&Suspend",      "TraySuspend",         "Suspend")
    AddTrayItem("E&xit",         "TrayExit",            "Close")

    Menu, % "Tray", % "Default", % "&Menu"
    Menu, % "Tray", % "Click", 1    ; single click = open the Menu
    Menu, % "Tray", % "NoMainWindow"
    Menu, % "Tray", % "Tip", % AppDescription    
}

ValidateTrayIcon(_paramName, ByRef icon) {
    /*
    Resolves variables in the icon and filters it.
    Returns true if the resolved path exists.
    */
    
    icon := GetResolvedPath(icon)
    if !icon {
        Menu, % "Tray", % "Icon", *
        return false
    }

    try {
        Menu, % "Tray", % "Icon", % LoadIcon(icon), , 1
        return true
    }

    if !_paramName
        return false

    LogError("Icon '" icon "' not found", "tray icon", "Specify the full path to the file")
    
    global Last
    icon := Last.%_paramName%
    return false
}

AddTrayItem(_title, _function, _icon, _options := "") {
    global ShowIcons, IconsSize

    Menu, % "Tray", % "Add", % _title, % _function, % _options
    if ShowIcons {
        try Menu, % "Tray", % "Icon", % _title, % CreateIcon(_icon),, % IconsSize
    }
}

TrayIssueTracker() {
    global AppIssueTracker
    Run, % AppIssueTracker
}

TrayErrorsLog() {
    global ErrorsLog
    Run, % ErrorsLog
}

TrayRestart() {
    Reload
}

TraySuspend() {
    global MainIcon, IconsDir, IconsSize, Last

    static toggle := 0
    toggle := !toggle

    static icons := {}
    if (IconsDir != Last.IconsDir || IconsSize != Last.IconsSize) {
        icons := {}
    }

    _icon := toggle ? "Suspend" : MainIcon
    if !icons.hasKey(_icon) {
        icons[_icon] := LoadIcon(_icon)
    }

    try Menu, % "Tray", % "Icon", % icons[_icon], , 1

    Suspend % toggle
    Pause % toggle
}

TrayExit() {
    ExitApp
}
