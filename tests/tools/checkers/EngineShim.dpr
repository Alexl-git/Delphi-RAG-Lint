program EngineShim;

{ Stands as drag-lint.exe beside a program under test and passes every call on to real\drag-lint.exe below it.
  delay.txt beside it (lines verb=milliseconds, or verb*text=milliseconds for calls whose arguments hold the text; the verb any = every verb) makes calls of a verb slow, so a test about a progress window does not need a slow
  computer; answer-<verb>.txt beside it is printed instead of the answer of the engine, so a test can take a capability away; calls.log gets one line per call: start tick, end tick (0 = was ended before its answer), exit code, arguments. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes;

const
  EXIT_NO_ENGINE = 97;
  WRITE_TRIES = 200;
  WRITE_WAIT_MS = 10;

{ The command line without the name of the program. }
function Arguments: string;
begin
  Result:= GetCommandLine;
  var Quote: Boolean:= False;
  for var I: Integer:= 1 to Length(Result) do
  begin
    if Result[I] = '"' then Quote:= not Quote;
    if (Result[I] = ' ') and not Quote then Exit(Trim(Copy(Result, I, MaxInt)));
  end;
  Result:= '';
end;

procedure Log(const pDir: string; const pLine: string);
begin
  var Line: UTF8String:= UTF8String(pLine + #13#10);
  for var I: Integer:= 1 to WRITE_TRIES do
  begin
    var F: THandle:= CreateFile(PChar(pDir + 'calls.log'), FILE_APPEND_DATA, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if F <> INVALID_HANDLE_VALUE then
    begin
      var Done: DWORD;
      WriteFile(F, Line[1], Length(Line), Done, nil);
      CloseHandle(F);
      Exit;
    end;
    Sleep(WRITE_WAIT_MS);
  end;
end;

function DelayFor(const pDir, pVerb, pArgs: string): Cardinal;
begin
  Result:= 0;
  if not FileExists(pDir + 'delay.txt') then Exit;
  var Lines: TStringList:= TStringList.Create;
  try
    try
      Lines.LoadFromFile(pDir + 'delay.txt', TEncoding.ASCII);
    except
      on EStreamError do Exit;
    end;
    for var I: Integer:= 0 to Lines.Count - 1 do
    begin
      var Parts: TArray<string>:= Lines.Names[I].Split(['*']);
      if (Length(Parts) > 0) and ((Parts[0] = pVerb) or (Parts[0] = 'any')) and ((Length(Parts) = 1) or pArgs.Contains(Parts[1])) then Result:= StrToIntDef(Lines.ValueFromIndex[I], 0);
    end;
  finally
    Lines.Free;
  end;
end;

var
  Code: DWORD;
  Info: TJobObjectExtendedLimitInformation;
  Pi: TProcessInformation;
  Si: TStartupInfo;
begin
  var Dir: string:= ExtractFilePath(ParamStr(0));
  var Args: string:= Arguments;
  var Start: UInt64:= GetTickCount64;
  Log(Dir, Format('%d'#9'0'#9'%d'#9'%s', [Start, GetCurrentProcessId, Args]));
  Sleep(DelayFor(Dir, ParamStr(1), Args));
  var Answer: string:= Dir + 'answer-' + ParamStr(1) + '.txt';
  if FileExists(Answer) then
  begin
    var Text: TStringList:= TStringList.Create;
    try
      Text.LoadFromFile(Answer, TEncoding.UTF8);
      Write(Text.Text);
    finally
      Text.Free;
    end;
    Log(Dir, Format('%d'#9'%d'#9'%d'#9'%s', [Start, GetTickCount64, GetCurrentProcessId, Args]));
    Exit;
  end;
  { ends the engine when this program is ended }
  var Job: THandle:= CreateJobObject(nil, nil);
  FillChar(Info, SizeOf(Info), 0);
  Info.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  SetInformationJobObject(Job, JobObjectExtendedLimitInformation, @Info, SizeOf(Info));
  FillChar(Si, SizeOf(Si), 0);
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES;
  Si.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
  Si.hStdOutput:= GetStdHandle(STD_OUTPUT_HANDLE);
  Si.hStdError:= GetStdHandle(STD_ERROR_HANDLE);
  var Exe: string:= Dir + 'real\drag-lint.exe';
  var Cmd: string:= '"' + Exe + '" ' + Args;
  UniqueString(Cmd);
  if not CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, True, CREATE_SUSPENDED, nil, nil, Si, Pi) then Halt(EXIT_NO_ENGINE);
  AssignProcessToJobObject(Job, Pi.hProcess);
  ResumeThread(Pi.hThread);
  WaitForSingleObject(Pi.hProcess, INFINITE);
  GetExitCodeProcess(Pi.hProcess, Code);
  Log(Dir, Format('%d'#9'%d'#9'%d'#9'%s', [Start, GetTickCount64, GetCurrentProcessId, Args]));
  Halt(Code);
end.