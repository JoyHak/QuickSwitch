
GetCommandLine(ByRef processId) {
    ; https://www.autohotkey.com/boards/viewtopic.php?p=526409#p526409
    static PROCESS_QUERY_INFORMATION := 0x400
    static PROCESS_VM_READ := 0x10

    hProc := DllCall("OpenProcess", "UInt", PROCESS_QUERY_INFORMATION | PROCESS_VM_READ, "Int", 0, "UInt", processId, "Ptr")

    IsWow64 := 0
    if A_Is64bitOS {
        DllCall("IsWow64Process", "Ptr", hProc, "UIntP", &IsWow64)
    }
    if (!A_Is64bitOS || IsWow64) {
        PtrSize := 4, PtrType := "UInt",  pPtr := "UIntP",  offsetCMD := 0x40
    } else {
        PtrSize := 8, PtrType := "Int64", pPtr := "Int64P", offsetCMD := 0x70
    }

    Ntdll := DllCall("LoadLibrary", "str", "ntdll.dll", "Ptr")
    failed := ""
    if (A_PtrSize < PtrSize) {    ; script 32, dest proc 64
        if !(QueryInformationProcess := DllCall("GetProcAddress", "Ptr", Ntdll, "AStr", "NtWow64QueryInformationProcess64", "Ptr"))
            failed := "NtWow64QueryInformationProcess64"
        if !(ReadProcessMemory := DllCall("GetProcAddress", "Ptr", Ntdll, "AStr", "NtWow64ReadVirtualMemory64", "Ptr"))
            failed := "NtWow64ReadVirtualMemory64"

        info := 0, szPBI := 48, offsetPEB := 8
    } else {
        if !(QueryInformationProcess := DllCall("GetProcAddress", "Ptr", Ntdll, "AStr", "NtQueryInformationProcess", "Ptr"))
            failed := "NtQueryInformationProcess"

        ReadProcessMemory := "ReadProcessMemory"
        if (A_PtrSize > PtrSize)  {  ; script 64, dest proc 32
            info := 26, szPBI := 8, offsetPEB := 0
        } else {   ; script and dest proc the same bitness
            info := 0, szPBI := PtrSize * 6, offsetPEB := PtrSize
        }
    }

    if failed {
        DllCall("CloseHandle", "Ptr", hProc)
        throw Exception("Unable to get pointer", GetProcessName(processId) " command line", failed ". PID: " processId)
    }

    VarSetCapacity(PBI, 48, 0)
    if DllCall(QueryInformationProcess, "Ptr", hProc, "UInt", info, "Ptr", &PBI, "UInt", szPBI, "UIntP", bytes := 0) {
        DllCall("CloseHandle", "Ptr", hProc)
        throw Exception("Unable to query process", GetProcessName(processId) " command line", "hProc: " hProc " PID: " processId)
    }

    pPEB := NumGet(&PBI + offsetPEB, PtrType)
    DllCall(ReadProcessMemory, "Ptr", hProc, PtrType, pPEB + PtrSize * 4, pPtr, pRUPP := 0, PtrType, PtrSize, "UIntP", bytes := 0)
    DllCall(ReadProcessMemory, "Ptr", hProc, PtrType, pRUPP + offsetCMD, "UShortP", szCMD := 0, PtrType, 2, "UIntP", bytes)
    DllCall(ReadProcessMemory, "Ptr", hProc, PtrType, pRUPP + offsetCMD + PtrSize, pPtr, pCMD := 0, PtrType, PtrSize, "UIntP", bytes)

    VarSetCapacity(buf, szCMD, 0)
    DllCall(ReadProcessMemory, "Ptr", hProc, PtrType, pCMD, "Ptr", &buf, PtrType, szCMD, "UIntP", &bytes)
    DllCall("CloseHandle", "Ptr", hProc)

    return StrGet(&buf, "UTF-16")
}

GetParentProcessId(ByRef processId) {
    ; https://www.autohotkey.com/boards/viewtopic.php?t=1428#p9115
    if !(_snapId := DllCall("CreateToolhelp32Snapshot", "UInt", 2, "UInt", 0))  ; TH32CS_SNAPPROCESS
        return

    _size := A_PtrSize = 8 ? 568 : 556
    VarSetCapacity(_entry, _size)
    Numput(_size, _entry, 0, "UInt")  ; dwSize

    _parentPid := 0
    _next := DllCall("Process32FirstW", "ptr", _snapId, "ptr", &_entry)
    while _next {
        if (processId = NumGet(_entry, 8, "UInt")) {  ; th32ProcessID
            _parentPid := NumGet(_entry, 16 + 2 * A_PtrSize, "UInt")  ; th32ParentProcessID
            break
        }
        _next := DllCall("Process32NextW", "ptr", _snapId, "ptr", &_entry)
    }

    DllCall("CloseHandle", "ptr", _snapId)
    return _parentPid
}

GetProcessName(ByRef processId, _includeExe := false) {
    WinGet, _name, % "ProcessName", % "ahk_pid " processId
    return _includeExe ? _name : SubStr(_name, 1, -4)
}

GetWinProcess(ByRef winId, _includeExe := false) {
    WinGet, _name, % "ProcessName", % "ahk_id " winId
    return _includeExe ? _name : SubStr(_name, 1, -4)
}

GetProcessId(ByRef winId) {
    WinGet, _pid, % "pid", % "ahk_id " winId
    return _pid
}

ProcessExist(ByRef processId) {
    Process, % "Exist", % processId
    return ErrorLevel
}