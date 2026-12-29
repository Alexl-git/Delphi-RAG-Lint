unit DLT.Others;

/// <summary>Other programs on this computer, by name and command line or path, and the addresses of the computer: what tests asked PowerShell for.</summary>

interface

uses
  System.SysUtils,
  Winapi.Windows;

type
  /// <summary>Processes a test did not start itself, for example a ping below an engine below a batch file.</summary>
  TDLOthers = class
  public
    /// <summary>The command line of a process.</summary>
    /// <param name="pPid">Process id.</param>
    /// <returns>The line; '' when the process is gone or closed to this user.</returns>
    class function CommandLine(pPid: DWORD): string; static;
    /// <summary>The program file of a process.</summary>
    /// <param name="pPid">Process id.</param>
    /// <returns>Full path; '' when the process is gone or closed to this user.</returns>
    class function Path(pPid: DWORD): string; static;
    /// <summary>The processes of a program that a test picks.</summary>
    /// <param name="pExeName">File name with extension; upper and lower case are the same.</param>
    /// <param name="pWanted">Says for a process id whether it is meant.</param>
    /// <returns>Process ids.</returns>
    class function Find(const pExeName: string; const pWanted: TFunc<DWORD, Boolean>): TArray<DWORD>; static;
    /// <summary>The processes of a program that name a text on their command line.</summary>
    /// <param name="pExeName">File name with extension.</param>
    /// <param name="pText">Plain text; upper and lower case are the same. An empty text finds nothing.</param>
    /// <returns>Process ids.</returns>
    class function Naming(const pExeName, pText: string): TArray<DWORD>; static;
    /// <summary>Ends processes; one that is gone already is no error.</summary>
    /// <param name="pPids">Process ids, just found.</param>
    class procedure Stop(const pPids: TArray<DWORD>); static;
    /// <summary>The IPv4 addresses of this computer without 127.* and 0.0.0.0.</summary>
    /// <returns>Dotted addresses; nil when there is none.</returns>
    /// <exception cref="EOSError">Windows did not give the table.</exception>
    class function LanAddresses: TArray<string>; static;
  end;

implementation

uses
  System.StrUtils,
  Winapi.IpHlpApi,
  Winapi.IpRtrMib,
  Winapi.TlHelp32;

const
  PROCESS_QUERY_LIMITED = $1000; // winnt.h; not in Winapi.Windows
  COMMAND_LINE_INFORMATION = 60; // ProcessCommandLineInformation, Windows 8.1 and later
  LONGEST_PATH = 32_768;
  LOOPBACK = 127;
  OCTET = $FF;

type
  TNtText = record
    Bytes, MaxBytes: Word;
    Text: PChar;
  end;
  PNtText = ^TNtText;

function NtQueryInformationProcess(pProcess: THandle; pKind: DWORD; pData: Pointer; pSize: DWORD; out pNeeded: DWORD): Integer; stdcall; external 'ntdll.dll';
function QueryFullProcessImageName(pProcess: THandle; pFlags: DWORD; pName: PChar; var pChars: DWORD): BOOL; stdcall; external kernel32 name 'QueryFullProcessImageNameW';

class function TDLOthers.CommandLine(pPid: DWORD): string;
var
  Data: TBytes;
  Needed: DWORD;
begin
  Result:= '';
  var Process: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, pPid);
  if Process = 0 then Exit;
  try
    NtQueryInformationProcess(Process, COMMAND_LINE_INFORMATION, nil, 0, Needed);
    if Needed < SizeOf(TNtText) then Exit;
    SetLength(Data, Needed);
    if NtQueryInformationProcess(Process, COMMAND_LINE_INFORMATION, @Data[0], Needed, Needed) < 0 then Exit;
    var Line: PNtText:= @Data[0];
    SetString(Result, Line.Text, Line.Bytes div SizeOf(Char));
  finally
    CloseHandle(Process);
  end;
end;

class function TDLOthers.Path(pPid: DWORD): string;
begin
  Result:= '';
  var Process: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, pPid);
  if Process = 0 then Exit;
  try
    var Chars: DWORD:= LONGEST_PATH;
    SetLength(Result, Chars);
    if not QueryFullProcessImageName(Process, 0, PChar(Result), Chars) then Chars:= 0;
    SetLength(Result, Chars);
  finally
    CloseHandle(Process);
  end;
end;

class function TDLOthers.Find(const pExeName: string; const pWanted: TFunc<DWORD, Boolean>): TArray<DWORD>;
var
  Entry: TProcessEntry32;
begin
  Result:= nil;
  var Snapshot: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Entry.dwSize:= SizeOf(Entry);
    var More: Boolean:= Process32First(Snapshot, Entry);
    while More do
    begin
      if SameText(Entry.szExeFile, pExeName) and pWanted(Entry.th32ProcessID) then Result:= Result + [Entry.th32ProcessID];
      More:= Process32Next(Snapshot, Entry);
    end;
  finally
    CloseHandle(Snapshot);
  end;
end;

class function TDLOthers.Naming(const pExeName, pText: string): TArray<DWORD>;
begin
  Result:= Find(pExeName,
    function(pPid: DWORD): Boolean
    begin
      Result:= (pText <> '') and ContainsText(CommandLine(pPid), pText);
    end);
end;

class procedure TDLOthers.Stop(const pPids: TArray<DWORD>);
begin
  for var Pid: DWORD in pPids do
  begin
    var Process: THandle:= OpenProcess(PROCESS_TERMINATE, False, Pid);
    if Process = 0 then Continue;
    TerminateProcess(Process, 1);
    CloseHandle(Process);
  end;
end;

class function TDLOthers.LanAddresses: TArray<string>;
var
  Data: TBytes;
  Size: ULONG;
begin
  Result:= nil;
  Size:= 0;
  GetIpAddrTable(nil, Size, False);
  SetLength(Data, Size + SizeOf(TMibIpAddrTable));
  Size:= Length(Data);
  var Table: PMIB_IPADDRTABLE:= @Data[0];
  var Error: DWORD:= GetIpAddrTable(Table, Size, False);
  if Error = ERROR_NO_DATA then Exit;
  if Error <> NO_ERROR then RaiseLastOSError(Error);
  var Row: PMibIpAddrRow:= @Table.table[0];
  for var I: Cardinal:= 1 to Table.dwNumEntries do
  begin
    var A: DWORD:= Row.dwAddr;
    if (A <> 0) and (A and OCTET <> LOOPBACK) then
      Result:= Result + [Format('%d.%d.%d.%d', [A and OCTET, (A shr 8) and OCTET, (A shr 16) and OCTET, A shr 24])]; // the first number is the lowest byte
    Inc(Row);
  end;
end;

end.
