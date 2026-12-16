; Static checks for AHK v1 source: direct function calls and common variable references.
; Dynamic names, external libraries, and every legacy command's output parameters are not inferred.
#Requires AutoHotkey v2.0
#SingleInstance Ignore
#ErrorStdOut
#Warn All, StdOut

;@Ahk2Exe-SetVersion 1.9.25
;@Ahk2Exe-SetInternalName Linter
;@Ahk2Exe-SetProductName QuickSwitch linter
;@Ahk2Exe-SetMainIcon ..\Icons\Bug.ico

;@Ahk2Exe-SetCopyright Rafaello
;@Ahk2Exe-SetCompanyName ToYu studio
;@Ahk2Exe-SetLegalTrademarks GPL-3.0 license

;@Ahk2Exe-Set IsSpecialBuild, 1
;@Ahk2Exe-Base C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe
;@Ahk2Exe-ConsoleApp

TraySetIcon(A_ScriptDir . "\..\Icons\Bug.ico")
root := A_ScriptDir . "\.."

keywords := MakeSet("and|or|not|is|in|contains|true|false|null|"
    . "if|else|while|until|for|loop|return|break|continue|try|catch|finally|throw|"
    . "global|local|static|byref|class|extends|new|this|super|base|"
    . "and|or|not|between|is|contains|case|default|switch|")
builtinFunctions := MakeSet("abs|acos|asc|asin|atan|ceil|chr|cos|dllcall|exception|"
    . "comobjactive|comobjconnect|comobjcreate|comobjenwrap|comobjerror|comobjflags|"
    . "comobjget|comobjparameter|comobjquery|comobjtype|comobjunwrap|comobjvalue|"
    . "exp|fileexist|floor|format|func|getkeystate|il_add|il_create|il_destroy|"
    . "fileopen|instr|isbyref|isfunc|islabel|isobject|istreatedasnumber|ln|log|"
    . "max|min|mod|numget|numput|objaddref|objrelease|onclipboardchange|"
    . "objgetaddress|objgetcapacity|objhasownprop|objhasownproperty|objrawget|objrawset|"
    . "menugethandle|onexit|onmessage|ord|round|regexmatch|regexreplace|registercallback|"
    . "resume|sb_seticon|sb_setparts|sb_settext|sin|sqrt|statusbargettext|"
    . "loadpicture|strget|strlen|strput|strpos|strreplace|strsplit|substr|tan|"
    . "transform|trim|ltrim|rtrim|format|varsetcapacity|vercompare|winactive|winexist|"
    . "getkeysc|object|array|isset|sleep|winactivate|winshow|isiconic|")
builtinVariables := MakeSet("errorlevel|clipboard|clipboardall|comspec|programfiles")
outputCommands := MakeSet("controlget|controlgettext|controlgetfocus|driveget|envget|"
    . "filegetattrib|filegetshortcut|filegettime|filegetsize|filegetversion|fileread|"
    . "fileselectfile|fileselectfolder|guicontrolget|input|inputbox|iniread|"
    . "mousegetpos|pixelgetcolor|regread|splitpath|statusbargettext|stringsplit|"
    . "stringgetpos|stringlen|stringmid|stringreplace|stringtrimleft|stringtrimright|"
    . "sysget|winget|wingetactivestats|wingetclass|wingetpos|wingettext|"
    . "controlgetpos|formattime|wingettitle|wingetpos|")


Print(msg) => FileAppend(msg '`n', 'CONOUT$')

ObjDef := Object.Prototype.DefineProp
StrDef(args*) => ObjDef(String.prototype, args*)
Ansi(s, code) => Format('{1}[0;{2}m{3}{1}[0m', Chr(27), code, s)

StrDef('black',   {get: (s) => Ansi(s, 30)})
StrDef('red',     {get: (s) => Ansi(s, 31)})
StrDef('orange',  {get: (s) => Ansi(s, 33)})
StrDef('magenta', {get: (s) => Ansi(s, 35)})
StrDef('gray',    {get: (s) => Ansi(s, 90)})
StrDef('crimson', {get: (s) => Ansi(s, 91)})
StrDef('green',   {get: (s) => Ansi(s, 92)})
StrDef('yellow',  {get: (s) => Ansi(s, 93)})
StrDef('blue',    {get: (s) => Ansi(s, 94)})
StrDef('purple',  {get: (s) => Ansi(s, 95)})
StrDef('cyan',    {get: (s) => Ansi(s, 96)})

StrDef('Lower',   {call: StrLower})

Map.Prototype.DefineProp('Format', {
    call: (ref, kind, message) => (ref["file"] . ":" . ref["line"] . ": ").gray . kind . " " . message
})

ExitApp(Main())


Main() {
    files := []
    files.Push(root . "\QuickSwitch.ahk")
    Loop Files, root . "\Lib\*.ahk", "R" {
        if (A_LoopFileName != "SettingsFrontend.ahk")
            files.Push(A_LoopFileFullPath)
    }

    functions := Map("showsettings", true)
    allFunctionRefs := ["showsettings"]
    topLevelRefs := []
    globalAssigned := Map("settingsid", true)
    
    ; Discover every v1 function before scanning references so calls and definitions
    ; in different files do not depend on file order.
    
    for library in files {
        if InStr(library, "Tests\")
            continue
        
        source := FileRead(library, "UTF-8")
        if RegExMatch(source, "im)^\s*#Requires\s+AutoHotkey\s+v2(?:\.|\s|$)")
            continue
        
        inBlockComment := false
        
        for lineNumber, sourceLine in StrSplit(source, "`n", "`r") {
            code := StripComments(sourceLine, &inBlockComment)
            
            if RegExMatch(code, "^\s*([A-Za-z_]\w*)\s*\((.*)\)\s*\{\s*$", &fnMatch)
                && !keywords.Has(fnMatch[1].Lower()) {
                name := fnMatch[1].Lower()
                fn := Map("name", fnMatch[1], "file", library, "line", lineNumber,
                    "params", Map(), "locals", Map(), "globals", Map(),
                    "globalAll", false, "assignments", Map(), "refs", [])
                
                AddParameters(fn, fnMatch[2])
                functions.Set(name, fn)
            }
        }
    }
    
    for library in files {
        source := FileRead(library, "UTF-8")
        if RegExMatch(source, "im)^\s*#Requires\s+AutoHotkey\s+v2(?:\.|\s|$)")
            continue
        
        lines := StrSplit(source, "`n", "`r")
        inBlockComment := false
        inContinuation := false
        active := false
        depth := 0
        current := 0
        
        for lineNumber, sourceLine in lines {
            if inContinuation {
                if RegExMatch(sourceLine, "^\s*\)\s*(?:`"|$)")
                    inContinuation := false
                continue
            }
            
            if (RegExMatch(sourceLine, "^\s*\(\s*(?:LTrim|RTrim|Join|Comments|,|%)")
                || (Trim(sourceLine) = "(" && lineNumber > 1
                    && RegExMatch(lines[lineNumber - 1], "(?::=|=)\s*`"?\s*$"))) {
                inContinuation := true
                continue
            }
            
            code := StripComments(sourceLine, &inBlockComment)
            if (Trim(code) = "")
                continue
            
            if !active {
                if (RegExMatch(code, "^\s*([A-Za-z_]\w*)\s*\((.*)\)\s*\{\s*$", &fnMatch)
                    && !keywords.Has(fnMatch[1].Lower())) {
                    name := fnMatch[1].Lower()
                    fn := Map("name", fnMatch[1], "file", library, "line", lineNumber,
                        "params", Map(), "locals", Map(), "globals", Map(),
                        "globalAll", false, "assignments", Map(), "refs", [])
                    
                    AddParameters(fn, fnMatch[2])
                    functions.Set(name, fn)
                    current := fn
                    active := true
                    depth := BraceDelta(code)
                    
                    if (depth <= 0) {
                        active := false
                        current := 0
                    }
                    continue
                }
                
                RecordAssignments(code, globalAssigned)
                AddReferences(code, library, lineNumber, topLevelRefs)
                FindCalls(code, library, lineNumber, allFunctionRefs)
                continue
            }
            
            if RegExMatch(code, "^\s*global(?:\s+(.+))?$", &decl) {
                if (Trim(decl[1]) = "")
                    current["globalAll"] := true
                else
                    AddDeclarationNames(current["globals"], decl[1])
            } else if RegExMatch(code, "^\s*Last\.(.+)\s*:=", &decl) {
                AddDeclarationNames(current["globals"], decl[1])
            } else if RegExMatch(code, "^\s*(?:local|static)\s+(.+)$", &decl) {
                AddDeclarationNames(current["locals"], decl[1])
            }
            
            RecordAssignments(code, current["assignments"])
            AddReferences(code, library, lineNumber, current["refs"])
            FindCalls(code, library, lineNumber, allFunctionRefs)
            
            depth += BraceDelta(code)
            if (depth <= 0) {
                active := false
                current := 0
            }
        }
    }
    
    for , fn in functions {
        if !(fn is Map)
            continue
            
        for variable, _ in fn["assignments"] {
            if (fn["globalAll"] || fn["globals"].Has(variable))
                globalAssigned.Set(variable, true)
        }
    }
    
    findings := []
    for ref in allFunctionRefs {
        key := (ref is Map) ? ref["name"].Lower() : ref.Lower()
        if !functions.Has(key) && !builtinFunctions.Has(key)
            findings.Push(ref.Format("function", 
                (ref["name"] . "()").blue)) . " is not defined"
    }
    
    for ref in topLevelRefs {
        name := ref["name"].Lower()
        if !IsBuiltinVariable(name) && !functions.Has(name) && !globalAssigned.Has(name)
            findings.Push(ref.Format("variable", 
                ref["name"].cyan . " is read but has no assignment"))
    }
    
    for , fn in functions {
        if !(fn is Map)
            continue
        
        reported := Map()
        for ref in fn["refs"] {
            name := ref["name"].Lower()
            if IsBuiltinVariable(name) || functions.Has(name)
                || fn["params"].Has(name) || fn["assignments"].Has(name)
                continue
            if (fn["globalAll"] || fn["globals"].Has(name)) && globalAssigned.Has(name)
                continue
            if reported.Has(name)
                continue
            reported.Set(name, true)
            findings.Push(ref.Format("variable",
                ref["name"].cyan . " is unassigned in " . (fn["name"] . "()").blue))
        }
    }
    
    if !findings.length {
        Print("No missing functions or unassigned variables found.".green)
        return 0
    }
    
    stats := ""
    for finding in findings
        stats .= finding . "`n"
    
    Print(stats)
    Print((findings.length . " issue(s).").red)
    return 1
}

MakeSet(names) {
    result := Map()
    for name in StrSplit(names, "|") {
        name := Trim(StrLower(name))
        if (name != "")
            result.Set(name, true)
    }
    return result
}

IsBuiltinVariable(name) {
    return SubStr(name, 1, 2) = "A_" 
        || builtinVariables.Has(name)
}

AddParameters(fn, text) {
    for parameter in StrSplit(text, ",") {
        if RegExMatch(Trim(parameter), "i)^(?:ByRef\s+)?([A-Za-z_]\w*)", &match)
            fn["params"].Set(match[1].Lower(), true)
    }
}

AddDeclarationNames(target, text) {
    if RegExMatch(text, "^\s*([A-Za-z_]\w*)", &match)
        target.Set(match[1].Lower(), true)
    
    pos := 1
    while (pos := RegExMatch(text, ",\s*([A-Za-z_]\w*)", &match, pos)) {
        target.Set(match[1].Lower(), true)
        pos := match.Pos + match.Len
    }
}

RecordAssignments(code, target) {
    pos := 1
    pattern := "\b([A-Za-z_]\w*)\s*(?::=|\+=|-=|\*=|/=|\.=|\|=|&=|\^=|>>=|<<=)"
    while (pos := RegExMatch(code, pattern, &match, pos)) {
        target.Set(match[1].Lower(), true)
        pos := match.Pos + match.Len
    }
    
    if RegExMatch(code, "^\s*([A-Za-z_]\w*)\s*=(?!=)", &legacyAssignment)
        target.Set(legacyAssignment[1].Lower(), true)
    if RegExMatch(code, "i)\bVarSetCapacity\s*\(\s*([A-Za-z_]\w*)\s*,", &capacityCall)
        target.Set(capacityCall[1].Lower(), true)
    if RegExMatch(code, "i)(?:^|})\s*catch\s+([A-Za-z_]\w*)\s*\{?", &catchVariable)
        target.Set(catchVariable[1].Lower(), true)
    
    RecordLegacyOutputs(code, target)
    RecordRegexMatchOutput(code, target)
    
    if (RegExMatch(code, "i)^\s*([A-Za-z_]\w*)\s*,\s*([A-Za-z_]\w*)", &command)
        && outputCommands.Has(command[1].Lower())) {
        target.Set(command[2].Lower(), true)
        if (command[1].Lower() = "mousegetpos" || command[1].Lower() = "wingetpos")
            AddCommandOutputTargets(code, 4, target)
        else if (command[1].Lower() = "wingetactivestats")
            AddCommandOutputTargets(code, 5, target)
        else if (command[1].Lower() = "filegetshortcut")
            AddCommandOutputTargets(code, 7, target)
        else if (command[1].Lower() = "splitpath")
            AddCommandOutputTargets(code, 5, target)
    }
    
    if RegExMatch(code, "i)^\s*for\s+([A-Za-z_]\w*)(?:\s*,\s*([A-Za-z_]\w*))?\s+in\b", &loopMatch) {
        target.Set(loopMatch[1].Lower(), true)
        if (loopMatch[2] != "")
            target.Set(loopMatch[2].Lower(), true)
    }
}

RecordLegacyOutputs(code, target) {
    if !RegExMatch(code, "i)^\s*(FileGetShortcut|ControlGetPos|FormatTime|WinGetTitle|WinGetPos|Gui)\s*,\s*(.*)$", &command)
        return
    
    name := command[1].Lower()
    if (name = "gui") {
        if RegExMatch(command[2], "i)\+Hwnd([A-Za-z_]\w*)", &hwnd)
            target.Set(hwnd[1].Lower(), true)
        return
    }
    
    args := StrSplit(command[2], ",")
    if (name = "filegetshortcut") {
        Loop Min(7, args.Length - 1) {
            output := Trim(args[A_Index + 1])
            if RegExMatch(output, "^(?:%\s*)?([A-Za-z_]\w*)$", &match)
                target.Set(match[1].Lower(), true)
        }
        return
    }
    
    outputCount := name = "controlgetpos" || name = "wingetpos" ? 4 : 1
    Loop Min(outputCount, args.Length) {
        output := Trim(args[A_Index])
        if RegExMatch(output, "^(?:%\s*)?([A-Za-z_]\w*)$", &match)
            target.Set(match[1].Lower(), true)
    }
}

RecordRegexMatchOutput(code, target) {
    if !RegExMatch(code, "i)\bRegExMatch\s*\(", &call)
        return
    
    args := CallArguments(code, call.Pos + call.Len - 1)
    if (args.Length < 3)
        return
    
    output := Trim(args[3])
    if RegExMatch(output, "^(?:%\s*)?([A-Za-z_]\w*)$", &match) {
        name := match[1].Lower()
        target.Set(name, true)
        Loop 20
            target.Set(name . A_Index, true)
    }
}

CallArguments(code, openPos) {
    args := []
    current := ""
    inString := false
    depth := 0
    index := openPos + 1
    
    while (index <= StrLen(code)) {
        char := SubStr(code, index, 1)
        if inString {
            current .= char
            if (char = "``") {
                index += 2
                current .= SubStr(code, index - 1, 1)
                continue
            }
            if (char = "`"")
                inString := false
        } else if (char = "`"") {
            inString := true
            current .= char
        } else if (char = "(") {
            depth += 1
            current .= char
        } else if (char = ")") {
            if (depth = 0) {
                args.Push(current)
                return args
            }
            depth -= 1
            current .= char
        } else if (char = "," && depth = 0) {
            args.Push(current)
            current := ""
        } else {
            current .= char
        }
        index += 1
    }
    return args
}

AddCommandOutputTargets(code, count, target) {
    pos := InStr(code, ",")
    if RegExMatch(code, ",\s*[A-Za-z_]\w*", &firstOutput, pos)
        pos := firstOutput.Pos + firstOutput.Len
    
    Loop count - 1 {
        pos := RegExMatch(code, ",\s*([A-Za-z_]\w*)", &match, pos)
        if !pos
            break
        target.Set(match[1].Lower(), true)
        pos := match.Pos + match.Len
    }
}

AddReferences(code, library, lineNumber, target) {
    refs := Map()
    pos := 1
    while (pos := RegExMatch(code, "([A-Za-z_]\w*)?%([A-Za-z_]\w*)%([A-Za-z_]\w*)?", &match, pos)) {
        refs.Set(StrLower(match[2]), match[2])
        pos := match.Pos + match.Len
    }
    code := RegExReplace(code, "[A-Za-z_]\w*%[A-Za-z_]\w*%[A-Za-z_]\w*", " ")
    code := RegExReplace(code, "%\s*[A-Za-z_]\w*%[A-Za-z_]\w*", " ")
    
    scanCode := RegExReplace(code, "[A-Za-z_]\w*(?:%[A-Za-z_]\w*%)+[A-Za-z_0-9]*", " ")
    scanCode := RegExReplace(scanCode, "%\s*[A-Za-z_]\w*%", " ")
    expressionStart := 0
    
    if RegExMatch(scanCode, ":=|(?:\+=|-=|\*=|/=|\.=|\|=|&=|\^=|>>=|<<=)", &operator)
        expressionStart := operator.Pos + operator.Len
    else if RegExMatch(scanCode, "i)^\s*(?:if|while|until|return|throw|for)\b", &expression)
        expressionStart := expression.Pos + expression.Len
    
    pos := 1
    while (pos := RegExMatch(scanCode, "\b[A-Za-z_][A-Za-z0-9_]*\b", &match, pos)) {
        name := match[0]
        lower := name.Lower()
        after := LTrim(SubStr(scanCode, match.Pos + match.Len))
        before := match.Pos > 1 ? SubStr(scanCode, match.Pos - 1, 1) : ""
        prefix := SubStr(scanCode, 1, match.Pos - 1)
        inParens := ((StrLen(prefix) - StrLen(StrReplace(prefix, "(", "")))
            > (StrLen(prefix) - StrLen(StrReplace(prefix, ")", ""))))
        inExpression := expressionStart && match.Pos >= expressionStart
        if ((inParens || inExpression)
            && !keywords.Has(lower)
            && !(SubStr(after, 1, 1) = "(")
            && before != "."
            && !IsObjectKey(scanCode, match.Pos + match.Len)
            && !IsBuiltinVariable(lower))
            refs.Set(lower, name)
        pos := match.Pos + match.Len
    }
    
    for name, displayName in refs
        target.Push(Map("name", displayName, "file", library, "line", lineNumber))
}

IsObjectKey(code, nameEnd) {
    nameStart := nameEnd
    while (nameStart > 1 && RegExMatch(SubStr(code, nameStart - 1, 1), "[A-Za-z0-9_]"))
        nameStart -= 1

    prefix := RTrim(SubStr(code, 1, nameStart - 1))
    rest := LTrim(SubStr(code, nameEnd))
    previous := SubStr(prefix, StrLen(prefix), 1)
    return SubStr(rest, 1, 1) = ":" && (previous = "{" || previous = ",")
}

FindCalls(code, library, lineNumber, target) {
    pos := 1
    scanCode := RegExReplace(code, "[A-Za-z_]\w*(?:%[A-Za-z_]\w*%)+[A-Za-z_0-9]*", " ")
    scanCode := RegExReplace(scanCode, "%\s*[A-Za-z_]\w*%", " ")
    
    while (pos := RegExMatch(scanCode, "\b([A-Za-z_]\w*)\(", &match, pos)) {
        before := match.Pos > 1 ? SubStr(scanCode, match.Pos - 1, 1) : ""
        name := match[1].Lower()
        if (before != "." && !keywords.Has(name)
            && !builtinFunctions.Has(name) && !IsBuiltinVariable(name)
            && SubStr(name, 1, 2) != "a_")
            target.Push(Map("name", match[1], "file", library, "line", lineNumber))
        pos := match.Pos + match.Len
    }
}

StripComments(line, &inBlock) {
    output := ""
    inString := false
    index := 1
    length := StrLen(line)
    while (index <= length) {
        pair := SubStr(line, index, 2)
        char := SubStr(line, index, 1)
        if inBlock {
            if (pair = "*/") {
                inBlock := false
                index += 2
            } else
                index += 1
            output .= " "
            continue
        }
        if inString {
            if (char = "``") {
                output .= "  "
                index += 2
                continue
            }
            if (char = "`"")
                inString := false
            output .= " "
            index += 1
            continue
        }
        if (pair = "/*") {
            inBlock := true
            output .= "  "
            index += 2
            continue
        }
        if (char = "`"") {
            inString := true
            output .= " "
            index += 1
            continue
        }
        if (char = ";")
            break
        output .= char
        index += 1
    }
    return output
}

BraceDelta(code) {
    return ((StrLen(code) - StrLen(StrReplace(code, "{", "")))
        - (StrLen(code) - StrLen(StrReplace(code, "}", ""))))
}