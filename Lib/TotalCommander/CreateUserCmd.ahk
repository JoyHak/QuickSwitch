CreateTotalUserCmd(ByRef ini, ByRef userCmd, ByRef internalCmd, ByRef param := "") {
    ; Creates userCmd in specified ini config.
    ; "userCmd" param must start with EM_

    try {
        loop, 4 {
            ; Read the contents of the config until it appears or the loop ends with an error
            IniRead, _section, % ini, % userCmd,, % A_Space
            if _section {
                if (A_Index = 1) {
                    LogInfo("Requested command that already exists: [" userCmd "] `n" _section "`nin `'" ini "`'`n", "NoTraytip")
                    return false
                }
            
                LogInfo("Created [" userCmd "] command:`n" _section "`nin `'" ini "`'`n")
                return true
            }

            if IsFile(ini) {
                ; Set normal attributes (write access)
                FileSetAttrib, % "N", % ini
                sleep, 20 * A_Index

                FileGetAttrib, _attr, % ini
                if InStr(_attr, "R")
                    throw Exception("File is read-only", "")
            }

            ; Create new section
            FileAppend, % "
            (LTrim
                # Please dont add commands with the same name
                [" userCmd "]
                cmd="   internalCmd  "
                param=" param        "

            )", % ini

            Sleep, 50 * A_Index
        }
        throw Exception("Unable to create configuration", "")

    } catch _e {
        throw Exception("Please create usercmd manually: `'" ini "`'"
                      , "TotalCmd config"
                      , _e.what " " _e.message " " _e.extra
                      . GetFileError(ini, A_LastError, true))
    }
}