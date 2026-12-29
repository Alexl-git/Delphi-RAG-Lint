program drag_lint_switch;

{ Turns language-server integrations on and off from a terminal.

  WHY IT IS A SEPARATE EXE, and deliberately dependency-free (RTL only -- no
  drag-lint units, no SQLite, no tree-sitter): its whole purpose is to work WHEN
  THE THING IT SWITCHES IS BROKEN. If drag-lint is ever registered as the IDE's
  Code Insight LSP and wedges, the recovery path cannot be "open Tools > Options
  in the IDE that is currently misbehaving", and it certainly cannot be "run the
  drag-lint binary that is the problem".

  Two jobs:

  * --delphi   the IDE's custom LSP registration. Task D0 (2026-08-18) settled
               the schema by diffing HKCU\Software\Embarcadero\BDS\37.0 across
               creating one entry through the New LSP Server Integration dialog.
               The diff was purely additive, and this header used to conclude
               that there is no "selected manager" value. THERE IS ONE (found
               2026-12-16, 1.69.1): the subkey LSP\UserDefined\<Name> only
               REGISTERS a server; the one the IDE uses for .pas is named by the
               value "Insight Manager" of Editor\Source Options\
               Borland.EditOptions.Pascal (stock: Borland.CodeInsight.LSP.Pascal).
               So --on writes both and remembers the value it replaced, and --off
               puts exactly that value back.

  * --kill-orphans  reaps stray DelphiLSP.exe / DelphiLSPMCPServer.exe. Not a
               nicety: on 2026-08-18, with bds.exe NOT RUNNING, 32 such
               processes were holding 375 MB, respawned by VS Code's Delphi MCP
               registration. They spawn on demand and nothing reaps them.

  Exit codes: 0 = did what was asked, 1 = already in that state (not an error),
  2 = target unavailable (host running, file locked), 3 = failure. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Win.Registry,
  Winapi.Windows,
  Winapi.TlHelp32;

const
  BDS_VER      = '37.0';
  REG_EMBT     = 'Software\Embarcadero\';
  REG_LSP_SUB  = '\LSP\UserDefined';
  REG_LSP_ROOT = REG_EMBT + 'BDS\' + BDS_VER + REG_LSP_SUB;
  ENTRY_NAME   = 'drag-lint';

  { Which server RAD Studio asks for Pascal: the Name of a registered entry, or a built-in manager. }
  REG_PASCAL_SUB = '\Editor\Source Options\Borland.EditOptions.Pascal';
  VAL_MANAGER    = 'Insight Manager';
  STOCK_MANAGER  = 'Borland.CodeInsight.LSP.Pascal';
  { What --on replaced, for --off. A key of our own under the profile: the IDE owns and may rewrite the others. }
  REG_MEMORY_SUB = '\drag-lint-switch';
  VAL_PREVIOUS   = 'Previous Insight Manager';   { the key without this value: there was no manager }

  EXIT_OK        = 0;
  EXIT_ALREADY   = 1;
  EXIT_BLOCKED   = 2;
  EXIT_FAILED    = 3;

  DWORD_HEX_DIGITS = 8;     { a REG_DWORD exported as dword:xxxxxxxx }
  LSP_TIMEOUT_MS   = 15000; { the IDE's per-request timeout for our entry }

type
  TAction = (acStatus, acOn, acOff, acKillOrphans);
  TTarget = (tgBoth, tgDelphi, tgVSCode);

var
  { The HKCU subkey holding custom LSP entries. Overridable ONLY so the guard
    can exercise create/backup/delete/restore against a scratch key.

    This is not test-only plumbing for its own sake: without it the only way to
    test the mutating paths is against HKCU\...\BDS\37.0, i.e. the developer's
    live IDE configuration -- which the battery would then rewrite on every one
    of its 300+ runs. A guard that damages the machine it runs on does not get
    run, and a path that does not get run is not guarded. }
  GRegLspRoot: string = REG_LSP_ROOT;

  { --vscode state. Workspace defaults to the CWD; the two host overrides exist
    ONLY so the guard is deterministic whether or not the owner has VS Code open
    (same rationale as --reg-root): --assume-host-running forces the BLOCKED
    path, --assume-host-stopped lets the mutating paths run regardless. }
  GWorkspace     : string = '';
  GAssumeRunning : Boolean = False;
  GAssumeStopped : Boolean = False;

{ True only when we are about to touch a key RAD Studio itself owns (any profile). The
  bds.exe refusal exists because the IDE flushes THAT key on exit and would undo
  an external change; a scratch --reg-root is not flushed by anything, so
  refusing there only made the guard depend on whether the owner had the IDE
  open. }
function IsLiveRegRoot: Boolean;
begin
  Result:= GRegLspRoot.StartsWith(REG_EMBT, True);
end;

{ ---------------------------------------------------------------- process -- }

function ProcessCount(const ANames: array of string; out ATotalBytes: UInt64): Integer;
var
  Snap: THandle;
  PE  : TProcessEntry32;
  I   : Integer;
  Nm  : string;
begin
  Result     := 0;
  ATotalBytes:= 0;
  Snap:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then Exit;
  try
    PE.dwSize:= SizeOf(PE);
    if not Process32First(Snap, PE) then Exit;
    repeat
      Nm:= PE.szExeFile;
      for I:= Low(ANames) to High(ANames) do
        if SameText(Nm, ANames[I]) then
        begin
          Inc(Result);
          Break;
        end;
    until not Process32Next(Snap, PE);
  finally
    CloseHandle(Snap);
  end;
end;

function KillByNames(const ANames: array of string; out AKilled: Integer): Boolean;
var
  Snap: THandle;
  PE  : TProcessEntry32;
  H   : THandle;
  I   : Integer;
  Nm  : string;
begin
  Result := True;
  AKilled:= 0;
  Snap:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then Exit(False);
  try
    PE.dwSize:= SizeOf(PE);
    if not Process32First(Snap, PE) then Exit;
    repeat
      Nm:= PE.szExeFile;
      for I:= Low(ANames) to High(ANames) do
        if SameText(Nm, ANames[I]) then
        begin
          H:= OpenProcess(PROCESS_TERMINATE, False, PE.th32ProcessID);
          if H <> 0 then
          try
            if TerminateProcess(H, 1) then Inc(AKilled);
          finally
            CloseHandle(H);
          end;
          Break;
        end;
    until not Process32Next(Snap, PE);
  finally
    CloseHandle(Snap);
  end;
end;

{ --------------------------------------------------------------- registry -- }

function EntryExists: Boolean;
var
  R: TRegistry;
begin
  R:= TRegistry.Create(KEY_READ);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    Result:= R.KeyExists(GRegLspRoot + '\' + ENTRY_NAME);
  finally
    R.Free;
  end;
end;

{ The profile key (Software\Embarcadero\BDS\37.0), or '' for a --reg-root that is not
  <profile>\LSP\UserDefined: then there are no editor options to look at. }
function ProfileRoot: string;
begin
  Result:= if GRegLspRoot.EndsWith(REG_LSP_SUB, True)
    then GRegLspRoot.Substring(0, GRegLspRoot.Length - Length(REG_LSP_SUB)) else '';
end;

{ False when the key or the value is absent; AValue is '' then. }
function ReadText(const AKey, AName: string; out AValue: string): Boolean;
var
  R: TRegistry;
begin
  AValue:= '';
  R:= TRegistry.Create(KEY_READ);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    Result:= R.OpenKeyReadOnly(AKey) and R.ValueExists(AName);
    if Result then AValue:= R.ReadString(AName);
  finally
    R.Free;
  end;
end;

function PascalManager(out AValue: string): Boolean;
begin
  Result:= ReadText(ProfileRoot + REG_PASCAL_SUB, VAL_MANAGER, AValue);
end;

{ The IDE asks our entry for Pascal. }
function IsSelected: Boolean;
var
  Manager: string;
begin
  Result:= (ProfileRoot <> '') and PascalManager(Manager) and SameText(Manager, ENTRY_NAME);
end;

function HasEditorOptions: Boolean;
var
  R: TRegistry;
begin
  R:= TRegistry.Create(KEY_READ);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    Result:= R.KeyExists(ProfileRoot + REG_PASCAL_SUB);
  finally
    R.Free;
  end;
end;

{ Remembers the current manager, then selects ours. Never remembers ours as the previous one. }
procedure SelectManager;
var
  R       : TRegistry;
  Previous: string   ;
  Had     : Boolean  ;
begin
  if IsSelected then Exit;
  Had:= PascalManager(Previous);
  R:= TRegistry.Create(KEY_ALL_ACCESS);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    if not R.OpenKey(ProfileRoot + REG_MEMORY_SUB, True) then
      raise ERegistryException.Create('cannot write HKCU\' + ProfileRoot + REG_MEMORY_SUB);
    if Had then R.WriteString(VAL_PREVIOUS, Previous)
    else if R.ValueExists(VAL_PREVIOUS) then R.DeleteValue(VAL_PREVIOUS);
    R.CloseKey;
    if not R.OpenKey(ProfileRoot + REG_PASCAL_SUB, False) then
      raise ERegistryException.Create('cannot write HKCU\' + ProfileRoot + REG_PASCAL_SUB);
    R.WriteString(VAL_MANAGER, ENTRY_NAME);
  finally
    R.Free;
  end;
end;

{ Puts the remembered manager back and forgets it. A manager that is no longer ours was chosen
  after --on and is left alone. Returns the line to print. }
function RestoreManager: string;
var
  R       : TRegistry;
  Memory  : string   ;
  Previous: string   ;
  Had     : Boolean  ;
begin
  Memory:= ProfileRoot + REG_MEMORY_SUB;
  R:= TRegistry.Create(KEY_ALL_ACCESS);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    if IsSelected then
    begin
      Had:= ReadText(Memory, VAL_PREVIOUS, Previous);
      if (not Had) and (not R.KeyExists(Memory)) then
      begin
        Had     := True;
        Previous:= STOCK_MANAGER;   { drag-lint was selected by hand: nothing remembered }
      end;
      if not R.OpenKey(ProfileRoot + REG_PASCAL_SUB, False) then
        raise ERegistryException.Create('cannot write HKCU\' + ProfileRoot + REG_PASCAL_SUB);
      if Had then
        R.WriteString(VAL_MANAGER, Previous)
      else if not R.DeleteValue(VAL_MANAGER) then
        raise ERegistryException.Create('cannot delete the value "' + VAL_MANAGER + '"');
      R.CloseKey;
      Result:= if Had then '"' + VAL_MANAGER + '" for Pascal is "' + Previous + '" again'
        else '"' + VAL_MANAGER + '" for Pascal is absent again';
    end
    else
      Result:= '"' + VAL_MANAGER + '" for Pascal was not drag-lint; left as it is';
    if R.KeyExists(Memory) then R.DeleteKey(Memory);
  finally
    R.Free;
  end;
end;

function ListEntries: TArray<string>;
var
  R : TRegistry;
  SL: TStringList;
begin
  SetLength(Result, 0);
  R := TRegistry.Create(KEY_READ);
  SL:= TStringList.Create;
  try
    R.RootKey:= HKEY_CURRENT_USER;
    if R.OpenKeyReadOnly(GRegLspRoot) then
    begin
      R.GetKeyNames(SL);
      Result:= SL.ToStringArray;
    end;
  finally
    SL.Free;
    R.Free;
  end;
end;

{ A .reg file regedit can import, so a revert never depends on THIS tool being
  present or working -- which is the whole point of the tool.

  Every REG_SZ is written as hex(1): UTF-16LE bytes. That is not gold-plating:
  InitString is legitimately MULTI-LINE -- for an empty JSON blob the dialog
  stores an open brace, CRLF, CRLF, a close brace, CRLF -- and a plain
  "key"="value" line cannot represent an embedded newline at all. Writing it
  the easy way would produce a backup that silently loses content, which is the
  worst possible defect in a backup.

  (Described in words rather than shown, deliberately: a CLOSING BRACE anywhere
  in this comment would END it, and the rest would be parsed as code. That is
  exactly how the first draft of this file failed to compile -- E2038 Illegal
  character -- and it is the same trap the header of drag-lint.dpr warns about.) }
function BackupEntry(const APath: string): Boolean;
var
  SL: TStringList;

  function HexSz(const AText: string): string;
  var
    Bytes: TBytes;
    Parts: TArray<string>;
    K    : Integer;
  begin
    { REG_SZ is stored NUL-terminated; regedit's hex(1) includes the terminator. }
    Bytes:= TEncoding.Unicode.GetBytes(AText + #0);
    SetLength(Parts, Length(Bytes));
    for K:= 0 to High(Bytes) do
      Parts[K]:= LowerCase(IntToHex(Bytes[K], 2));
    Result:= string.Join(',', Parts);
  end;

  { One key with all its values, or only AOnly. False when the key is absent. }
  function AddKey(const AKey: string; const AOnly: string = ''): Boolean;
  var
    R   : TRegistry  ;
    Vals: TStringList;
  begin
    R   := TRegistry.Create(KEY_READ);
    Vals:= TStringList.Create;
    try
      R.RootKey:= HKEY_CURRENT_USER;
      Result:= R.OpenKeyReadOnly(AKey);
      if not Result then Exit;
      SL.Add('[HKEY_CURRENT_USER\' + AKey + ']');
      R.GetValueNames(Vals);
      for var Name in Vals do
        if (AOnly = '') or SameText(AOnly, Name) then
          case R.GetDataType(Name) of
            rdInteger:
              SL.Add(Format('"%s"=dword:%s', [Name, LowerCase(IntToHex(R.ReadInteger(Name), DWORD_HEX_DIGITS))]));
            rdString, rdExpandString:
              SL.Add(Format('"%s"=hex(1):%s', [Name, HexSz(R.ReadString(Name))]));
          end;
      SL.Add('');
    finally
      Vals.Free;
      R.Free;
    end;
  end;

begin
  Result:= False;
  SL:= TStringList.Create;
  try
    SL.Add('Windows Registry Editor Version 5.00');
    SL.Add('');
    if (not AddKey(GRegLspRoot + '\' + ENTRY_NAME)) and (not IsSelected) then Exit;
    if IsSelected then
    begin
      AddKey(ProfileRoot + REG_PASCAL_SUB, VAL_MANAGER);
      AddKey(ProfileRoot + REG_MEMORY_SUB);
    end;
    { UTF-16LE with BOM: what regedit writes, and what it expects for the
      "Version 5.00" header. An ANSI file here imports as mojibake. }
    SL.SaveToFile(APath, TEncoding.Unicode);
    Result:= True;
  finally
    SL.Free;
  end;
end;

function DeleteEntry: Boolean;
var
  R: TRegistry;
begin
  R:= TRegistry.Create(KEY_ALL_ACCESS);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    if not R.KeyExists(GRegLspRoot + '\' + ENTRY_NAME) then Exit(True);
    Result:= R.DeleteKey(GRegLspRoot + '\' + ENTRY_NAME);
  finally
    R.Free;
  end;
end;

function CreateEntry(const AExePath, AParams, ALanguageId: string; ATimeoutMs: Integer): Boolean;
var
  R: TRegistry;
begin
  Result:= False;
  R:= TRegistry.Create(KEY_ALL_ACCESS);
  try
    R.RootKey:= HKEY_CURRENT_USER;
    if not R.OpenKey(GRegLspRoot + '\' + ENTRY_NAME, True) then Exit;
    R.WriteString ('Name'      , ENTRY_NAME );
    R.WriteString ('FileName'  , AExePath   );
    R.WriteString ('Parameters', AParams    );
    R.WriteString ('LanguageId', ALanguageId);
    R.WriteInteger('Timeout'   , ATimeoutMs );
    R.WriteString ('InitString', '{'#13#10#13#10'}'#13#10);
    Result:= True;
  finally
    R.Free;
  end;
end;

{ True when --on names a file or a command line (each '' when not given) other than the registered one. }
function ChangesEntry(const AExePath, AParams: string): Boolean;
var
  Exe   : string;
  Params: string;
begin
  ReadText(GRegLspRoot + '\' + ENTRY_NAME, 'FileName', Exe);
  ReadText(GRegLspRoot + '\' + ENTRY_NAME, 'Parameters', Params);
  Result:= ((AExePath <> '') and not SameText(AExePath, Exe)) or ((AParams <> '') and (AParams <> Params));
end;

{ ----------------------------------------------------------------- report -- }

procedure Banner;
begin
  Writeln('drag-lint-switch -- turn language-server integrations on and off');
  Writeln('');
  Writeln('  drag-lint-switch [--status]                   report both targets (default; never changes anything)');
  Writeln('  drag-lint-switch --delphi --status|--on|--off  the server RAD Studio uses for Pascal: --on registers');
  Writeln('                    drag-lint and selects it ("Insight Manager" of the Pascal editor options),');
  Writeln('                    --off restores the previous server; takes effect at the next IDE start');
  Writeln('  drag-lint-switch --vscode --status|--on|--off  servers["delphi-lsp"] in <workspace>\.vscode\mcp.json');
  Writeln('  drag-lint-switch --kill-orphans                kill stray DelphiLSP / DelphiLSPMCPServer processes');
  Writeln('');
  Writeln('  --profile <name>  with --delphi: the RAD Studio registry profile (bds -r <name>; default BDS)');
  Writeln('  --exe <path>      with --delphi --on: the server executable to register (not needed when one is)');
  Writeln('  --params <args>   with --delphi --on: the command line the IDE launches it with');
  Writeln('                    (e.g. "lsp --proxy"); default empty; while it is on, --on with another --exe or --params');
  Writeln('                    changes the registration');
  Writeln('  --backup-dir <d>  where --off writes its .reg backup (default: %TEMP%)');
  Writeln('  --workspace <d>   with --vscode: the workspace folder (default: current directory)');
  Writeln('  --template <f>    with --vscode --on: JSON file holding the entry, when no backup exists');
  Writeln('  --reg-root <key>  HKCU subkey holding the entries (testing only; defaults to');
  Writeln('                    Software\Embarcadero\BDS\' + BDS_VER + '\LSP\UserDefined)');
  Writeln('');
  Writeln('  exit 0 = done, 1 = already in that state, 2 = blocked (host running), 3 = failed');
end;

procedure ReportDelphi;
var
  Names     : TArray<string>;
  Key       : string        ;
  Exe       : string        ;
  Params    : string        ;
  Manager   : string        ;
  HasManager: Boolean       ;
  Bytes     : UInt64        ;
begin
  Writeln('--delphi  (HKCU\' + GRegLspRoot + ')');
  Names:= ListEntries;
  if Length(Names) = 0 then
    Writeln('    no custom LSP entries registered')
  else
    for var Item in Names do
      Writeln('    entry: ' + Item + (if SameText(Item, ENTRY_NAME) then '   <-- ours' else ''));
  Writeln('    drag-lint registered: ' + (if EntryExists then 'YES' else 'no'));
  Key:= GRegLspRoot + '\' + ENTRY_NAME;
  ReadText(Key, 'FileName', Exe);
  if EntryExists then
  begin
    ReadText(Key, 'Parameters', Params);
    Writeln('    registered command  : ' + Exe + ' ' + Params);
  end;
  if ProfileRoot = '' then
    Writeln('    active for Pascal: unknown (--reg-root is not a <profile>' + REG_LSP_SUB + ' key)')
  else
  begin
    HasManager:= PascalManager(Manager);
    Writeln('    "' + VAL_MANAGER + '" for Pascal: ' + (if HasManager then '"' + Manager + '"' else 'absent'));
    if not IsSelected then
      Writeln('    active for Pascal: no (RAD Studio uses the server named above)')
    else if not EntryExists then
      Writeln('    active for Pascal: no (drag-lint is selected but not registered)')
    else if not TFile.Exists(Exe) then
      Writeln('    active for Pascal: no (the registered executable is missing)')
    else
      Writeln('    active for Pascal: YES');
    if IsLiveRegRoot and (ProcessCount(['bds.exe'], Bytes) > 0) then
      Writeln('    note: RAD Studio is running; it uses what was selected when it started');
  end;
end;

{ ---------------------------------------------------------- vscode mcp.json -- }

const
  VSC_SERVER = 'delphi-lsp';
  BACKUP_CLASH_WAIT_MS = 1100;   { just over the 1 s granularity of the backup file name }

function VSCodeMcpPath: string;
begin
  Result:= TPath.Combine(TPath.Combine(
    if GWorkspace = '' then GetCurrentDir else GWorkspace, '.vscode'), 'mcp.json');
end;

function VSCodeRunning: Boolean;
var
  Bytes: UInt64;
begin
  if GAssumeRunning then Exit(True);
  if GAssumeStopped then Exit(False);
  Result:= ProcessCount(['Code.exe'], Bytes) > 0;
end;

{ Parses AText as a JSON object the caller owns; nil if it is not one. }
function ParseObject(const AText: string): TJSONObject;
var
  V: TJSONValue;
begin
  V:= TJSONObject.ParseJSONValue(AText);
  if V is TJSONObject then Exit(TJSONObject(V));
  V.Free;
  Result:= nil;
end;

procedure WriteJson(const APath: string; AObj: TJSONObject);
begin
  TFile.WriteAllText(APath, AObj.Format(2) + #13#10, TUTF8Encoding.Create(False));
end;

{ The "servers" object of ARoot (not owned), or nil. }
function ServersOf(ARoot: TJSONObject): TJSONObject;
var
  V: TJSONValue;
begin
  V:= ARoot.GetValue('servers');
  Result:= if V is TJSONObject then TJSONObject(V) else nil;
end;

{ Newest mcp.json.draglint-*.bak beside AMcpPath (names sort chronologically). }
function NewestBackup(const AMcpPath: string): string;
var
  Files: TArray<string>;
begin
  Result:= '';
  if not TDirectory.Exists(TPath.GetDirectoryName(AMcpPath)) then Exit;
  Files:= TDirectory.GetFiles(TPath.GetDirectoryName(AMcpPath), 'mcp.json.draglint-*.bak');
  for var Item in Files do
    if CompareText(Item, Result) > 0 then Result:= Item;
end;

function BackupName(const APath: string): string;
begin
  Result:= APath + '.draglint-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.bak';
end;

function VSCodeOff: Integer;
var
  Path, Bak: string;
  Root     : TJSONObject;
  Servers  : TJSONObject;
begin
  Path:= VSCodeMcpPath;
  if VSCodeRunning then
  begin
    Writeln('BLOCKED: VS Code (Code.exe) is running. Close it first.');
    Exit(EXIT_BLOCKED);
  end;
  if not TFile.Exists(Path) then
  begin
    Writeln('already off: no ' + Path);
    Exit(EXIT_ALREADY);
  end;
  Root:= ParseObject(TFile.ReadAllText(Path));
  if Root = nil then
  begin
    Writeln('ERROR: not a JSON object (comments are not supported): ' + Path);
    Exit(EXIT_FAILED);
  end;
  try
    Servers:= ServersOf(Root);
    if (Servers = nil) or (Servers.GetValue(VSC_SERVER) = nil) then
    begin
      Writeln('already off: no "' + VSC_SERVER + '" in ' + Path);
      Exit(EXIT_ALREADY);
    end;
    Bak:= BackupName(Path);
    if TFile.Exists(Bak) then
    begin
      Sleep(BACKUP_CLASH_WAIT_MS);   { names are second-granular; a clash would overwrite a backup }
      Bak:= BackupName(Path);
    end;
    TFile.Copy(Path, Bak, False);
    Writeln('backup: ' + Bak);
    Servers.RemovePair(VSC_SERVER).Free;
    WriteJson(Path, Root);
  finally
    Root.Free;
  end;
  Writeln('off: "' + VSC_SERVER + '" removed from ' + Path);
  Result:= EXIT_OK;
end;

{ The entry to restore: --template wins, else the newest backup's. nil + a
  message when there is none. Caller owns the result. }
function LoadEntry(const APath, ATemplate: string): TJSONObject;
var
  Src : string;
  Bak : TJSONObject;
begin
  Result:= nil;
  if ATemplate <> '' then
  begin
    if TFile.Exists(ATemplate) then
    begin
      Result:= ParseObject(TFile.ReadAllText(ATemplate));
      if Result = nil then Writeln('ERROR: template is not a JSON object: ' + ATemplate);
    end
    else
      Writeln('ERROR: no such file: ' + ATemplate);
    Exit;
  end;
  Src:= NewestBackup(APath);
  if Src = '' then
  begin
    Writeln('no backup to restore -- pass --template <file>');
    Exit;
  end;
  Bak:= ParseObject(TFile.ReadAllText(Src));
  try
    if (Bak <> nil) and (ServersOf(Bak) <> nil)
       and (ServersOf(Bak).GetValue(VSC_SERVER) is TJSONObject) then
      Result:= TJSONObject(ServersOf(Bak).GetValue(VSC_SERVER).Clone)
    else
      Writeln('ERROR: no usable "' + VSC_SERVER + '" entry in ' + Src);
  finally
    Bak.Free;
  end;
end;

function VSCodeOn(const ATemplate: string): Integer;
var
  Path   : string;
  Root   : TJSONObject;
  Entry  : TJSONObject;
  Servers: TJSONObject;
begin
  Path:= VSCodeMcpPath;
  if VSCodeRunning then
  begin
    Writeln('BLOCKED: VS Code (Code.exe) is running. Close it first.');
    Exit(EXIT_BLOCKED);
  end;
  if TFile.Exists(Path) then
  begin
    Root:= ParseObject(TFile.ReadAllText(Path));
    if Root = nil then
    begin
      Writeln('ERROR: not a JSON object (comments are not supported): ' + Path);
      Exit(EXIT_FAILED);
    end;
  end
  else
    Root:= TJSONObject.Create;
  try
    Servers:= ServersOf(Root);
    if (Servers <> nil) and (Servers.GetValue(VSC_SERVER) <> nil) then
    begin
      Writeln('already on: "' + VSC_SERVER + '" is in ' + Path);
      Exit(EXIT_ALREADY);
    end;
    Entry:= LoadEntry(Path, ATemplate);
    if Entry = nil then Exit(EXIT_FAILED);
    if Servers = nil then
    begin
      Servers:= TJSONObject.Create;
      Root.AddPair('servers', Servers);
    end;
    Servers.AddPair(VSC_SERVER, Entry);
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Path));
    WriteJson(Path, Root);
  finally
    Root.Free;
  end;
  Writeln('on: "' + VSC_SERVER + '" added to ' + Path);
  Result:= EXIT_OK;
end;

procedure ReportVSCode;
var
  N    : Integer;
  Bytes: UInt64 ;
  Root : TJSONObject;
begin
  Writeln('--vscode  (' + VSCodeMcpPath + ')');
  N:= ProcessCount(['DelphiLSP.exe', 'DelphiLSPMCPServer.exe'], Bytes);
  Writeln(Format('    DelphiLSP / MCP processes running: %d', [N]));
  Writeln(Format('    Code.exe running: %d', [ProcessCount(['Code.exe'], Bytes)]));
  Writeln('    mcp.json: ' + (if TFile.Exists(VSCodeMcpPath) then 'present' else 'absent'));
  Root:= nil;
  if TFile.Exists(VSCodeMcpPath) then Root:= ParseObject(TFile.ReadAllText(VSCodeMcpPath));
  try
    Writeln('    ' + VSC_SERVER + ': ' + (if (Root <> nil) and (ServersOf(Root) <> nil)
      and (ServersOf(Root).GetValue(VSC_SERVER) <> nil) then 'present' else 'absent'));
  finally
    Root.Free;
  end;
  { Workspace-level only: the user-level registration inside state.vscdb is not
    read (this tool is dependency-free; a guess would be presented as a fact). }
  Writeln('    scope: workspace mcp.json only (state.vscdb is not read)');
end;

procedure ReportHosts;
var
  Bytes: UInt64;
begin
  Writeln('hosts');
  Writeln(Format('    bds.exe running : %d', [ProcessCount(['bds.exe' ], Bytes)]));
  Writeln(Format('    Code.exe running: %d', [ProcessCount(['Code.exe'], Bytes)]));
end;

{ ------------------------------------------------------------------- main -- }

var
  Action    : TAction;
  Target    : TTarget;
  I         : Integer;
  A         : string ;
  ExePath   : string ;
  Params    : string ;
  BackupDir : string ;
  BackupPath: string ;
  Killed    : Integer;
  Bytes     : UInt64 ;
  Template  : string ;
begin
  Action   := acStatus;
  Target   := tgBoth  ;
  ExePath  := ''      ;
  BackupDir:= ''      ;
  Params   := ''      ;
  Template := ''      ;
  try
    I:= 1;
    while I <= ParamCount do
    begin
      A:= LowerCase(ParamStr(I));
      if      A = '--delphi'       then Target:= tgDelphi
      else if A = '--vscode'       then Target:= tgVSCode
      else if A = '--status'       then Action:= acStatus
      else if A = '--on'           then Action:= acOn
      else if A = '--off'          then Action:= acOff
      else if A = '--kill-orphans' then Action:= acKillOrphans
      else if (A = '--exe') and (I < ParamCount) then
      begin
        Inc(I);
        ExePath:= ParamStr(I);
      end
      else if (A = '--params') and (I < ParamCount) then
      begin
        Inc(I);
        Params:= ParamStr(I);
      end
      else if (A = '--backup-dir') and (I < ParamCount) then
      begin
        Inc(I);
        BackupDir:= ParamStr(I);
      end
      else if (A = '--workspace') and (I < ParamCount) then
      begin
        Inc(I);
        GWorkspace:= ParamStr(I);
      end
      else if (A = '--template') and (I < ParamCount) then
      begin
        Inc(I);
        Template:= ParamStr(I);
      end
      else if A = '--assume-host-running' then GAssumeRunning:= True
      else if A = '--assume-host-stopped' then GAssumeStopped:= True
      else if (A = '--reg-root') and (I < ParamCount) then
      begin
        Inc(I);
        GRegLspRoot:= ParamStr(I);
      end
      else if (A = '--profile') and (I < ParamCount) then
      begin
        Inc(I);
        GRegLspRoot:= REG_EMBT + ParamStr(I) + '\' + BDS_VER + REG_LSP_SUB;
      end
      else if (A = '--help') or (A = '-h') or (A = '/?') then
      begin
        Banner;
        Halt(EXIT_OK);
      end
      else
      begin
        Writeln('ERROR: unknown argument: ' + ParamStr(I));
        Banner;
        Halt(EXIT_FAILED);
      end;
      Inc(I);
    end;

    case Action of
      acKillOrphans:
        begin
          { The 2026-08-18 caveat, honoured rather than glossed: these are often
            NOT orphans in the strict sense -- their parent VS Code window may
            still be alive, and killing them breaks the Delphi MCP in that
            window until it is reopened. Say so instead of claiming a cleanup. }
          if ProcessCount(['Code.exe'], Bytes) > 0 then
            Writeln('NOTE: VS Code is running. Any of these owned by a live window will break');
          Writeln('      that window''s Delphi MCP until it is reopened. They respawn on demand.');
          if not KillByNames(['DelphiLSP.exe', 'DelphiLSPMCPServer.exe'], Killed) then
          begin
            Writeln('ERROR: could not enumerate processes');
            Halt(EXIT_FAILED);
          end;
          Writeln(Format('killed %d process(es)', [Killed]));
          if Killed = 0 then Halt(EXIT_ALREADY);
          Halt(EXIT_OK);
        end;

      acStatus:
        begin
          ReportHosts;
          Writeln('');
          if Target in [tgBoth, tgDelphi] then
          begin
            ReportDelphi;
            Writeln('');
          end;
          if Target in [tgBoth, tgVSCode] then
          begin
            ReportVSCode;
            Writeln('');
          end;
          Halt(EXIT_OK);
        end;

      acOff:
        begin
          if Target = tgVSCode then Halt(VSCodeOff);
          if Target <> tgDelphi then
          begin
            Writeln('ERROR: --off is implemented for --delphi only');
            Halt(EXIT_FAILED);
          end;
          { The IDE holds its settings in memory and flushes on exit, so an
            external delete during a live session is simply resurrected. Refuse
            rather than appear to work.

            ONLY FOR THE LIVE KEY. RAD Studio flushes the key it owns; it has
            never heard of a scratch --reg-root, and blocking there made
            DLTester DLT.V170proxytwins2.Switch fail for the single reason that someone had
            the IDE open -- which it did, in the battery of 2026-08-19. A test
            whose result depends on whether the owner happens to be working is
            not a test, and an intermittently red battery costs more than the
            over-broad check ever bought. The real-use path is unchanged. }
          if IsLiveRegRoot and (ProcessCount(['bds.exe'], Bytes) > 0) then
          begin
            Writeln('BLOCKED: bds.exe is running. Close RAD Studio first -- it rewrites these');
            Writeln('         settings on exit and would undo this change.');
            Halt(EXIT_BLOCKED);
          end;
          if not (EntryExists or IsSelected) then
          begin
            Writeln('already off: no "' + ENTRY_NAME + '" entry registered');
            Halt(EXIT_ALREADY);
          end;
          if BackupDir = '' then BackupDir:= TPath.GetTempPath;
          BackupPath:= TPath.Combine(BackupDir,
            Format('draglint-lsp-entry-backup-%s.reg', [FormatDateTime('yyyymmdd-hhnnss', Now)]));
          if not BackupEntry(BackupPath) then
          begin
            Writeln('ERROR: could not write the backup; refusing to delete without one');
            Halt(EXIT_FAILED);
          end;
          Writeln('backup: ' + BackupPath);
          { First the selection, then the entry: the IDE is never left asking for a server that is gone. }
          if ProfileRoot <> '' then Writeln(RestoreManager);
          if not DeleteEntry then
          begin
            Writeln('ERROR: backup written but the delete failed');
            Halt(EXIT_FAILED);
          end;
          Writeln('off: "' + ENTRY_NAME + '" unregistered. Restore with:');
          Writeln('     reg import "' + BackupPath + '"');
          Halt(EXIT_OK);
        end;

      acOn:
        begin
          if Target = tgVSCode then Halt(VSCodeOn(Template));
          if Target <> tgDelphi then
          begin
            Writeln('ERROR: --on is implemented for --delphi only');
            Halt(EXIT_FAILED);
          end;
          { Live key only -- see the note on the --off site above. }
          if IsLiveRegRoot and (ProcessCount(['bds.exe'], Bytes) > 0) then
          begin
            Writeln('BLOCKED: bds.exe is running. Close RAD Studio first.');
            Halt(EXIT_BLOCKED);
          end;
          if EntryExists and (IsSelected or (ProfileRoot = '')) and not ChangesEntry(ExePath, Params) then
          begin
            Writeln('already on: "' + ENTRY_NAME + '" is registered' + (if IsSelected then ' and selected for Pascal' else ''));
            Halt(EXIT_ALREADY);
          end;
          if (ProfileRoot <> '') and (not HasEditorOptions) then
          begin
            Writeln('ERROR: no HKCU\' + ProfileRoot + REG_PASCAL_SUB);
            Writeln('       RAD Studio has not saved its editor options in this profile; start and close it once.');
            Halt(EXIT_FAILED);
          end;
          { Already on, and another file or command line is asked for (2.13): what is not given stays. }
          if EntryExists and IsSelected and (Params = '') then ReadText(GRegLspRoot + '\' + ENTRY_NAME, 'Parameters', Params);
          { Registered, not selected (what 1.69.0 and older left): without --exe keep that registration. }
          if (ExePath = '') and EntryExists then
          begin
            ReadText(GRegLspRoot + '\' + ENTRY_NAME, 'FileName', ExePath);
            if Params = '' then ReadText(GRegLspRoot + '\' + ENTRY_NAME, 'Parameters', Params);
          end;
          if ExePath = '' then
          begin
            Writeln('ERROR: --on needs --exe <path to the LSP server executable>');
            Halt(EXIT_FAILED);
          end;
          { A registered entry pointing at a missing file is NOT inert: the IDE
            launches it and retries forever, reporting "LSP server is not
            responding. Sending restart." Observed on 2026-08-18 with a
            throwaway entry. Refuse to create one. }
          if not TFile.Exists(ExePath) then
          begin
            Writeln('ERROR: no such file: ' + ExePath);
            Writeln('       Registering a missing executable makes the IDE retry it forever.');
            Halt(EXIT_FAILED);
          end;
          { Params, not ''. CreateEntry has always WRITTEN this value and the
            parser could never SUPPLY it, so every registration this tool made
            launched the server with an empty command line. Survivable for the
            plain LSP; fatal for the merge proxy, which is selected BY a
            parameter -- the IDE would have got a server that never enters proxy
            mode, and it would have read as the proxy failing. }
          if not CreateEntry(ExePath, Params, 'pascal', LSP_TIMEOUT_MS) then
          begin
            Writeln('ERROR: could not write the registry entry');
            Halt(EXIT_FAILED);
          end;
          if ProfileRoot <> '' then SelectManager;
          Writeln('on: "' + ENTRY_NAME + '" -> ' + ExePath + (if IsSelected then ', selected for Pascal; starts with the next RAD Studio' else ''));
          Writeln('note: RAD Studio writes <Project>.delphilsp.json only while its own server is selected, and lsp --proxy needs that');
          Writeln('      file. A new project, or one with new options: --off, open the project once in RAD Studio, close it, --on.');
          Halt(EXIT_OK);
        end;
    end;
  except
    on E: Exception do
    begin
      Writeln('ERROR: ' + E.ClassName + ': ' + E.Message);
      Halt(EXIT_FAILED);
    end;
  end;
end.
