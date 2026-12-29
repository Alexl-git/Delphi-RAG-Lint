unit DRagLint.Core.EurekaLogStart;

/// <summary>Keeps EurekaLog from ending threads by force when the program starts. Stands before ExceptionLog7 in the uses clause of
/// a program with EurekaLog; DRagLint.Core.EurekaLogStarted stands behind it and puts EurekaLog's settings back.</summary>
/// <remarks>EurekaLog 7.17 (ESysInfo._InitializeSysInfo) starts a thread at every program start, waits two seconds for it and then ends it with
/// TerminateThread. On a full machine the thread can hold the Windows loader lock at that moment: the lock is never free again and the program
/// hangs for ever before its first line. The thread is started when no e-mail address of the user is stored, and the placeholder EurekaLog stores
/// itself does not count as one. There is no option against it. So while EurekaLog starts it reads its settings from a file of ours that holds an
/// address. Nothing is sent to it: it is read once, for this decision, and never reaches a report. The user's settings in the registry are neither
/// read nor written in that time. Without the file (a folder that cannot be written) EurekaLog starts as it always did.
/// <para>2.12: a second thread had the same end (ExceptionLog7, SearchTThreadExecuteRetAddr). It only finds out from which place TThread calls
/// Execute, and is ended after 0.6 seconds. We find that place first, with a thread nobody ends, and EurekaLog then does not look for it.</para>
/// <para>Test: TDLTV210CelogErrorReportTest.SlowThreadsAtTheStartAreNotEnded.</para></remarks>

interface

/// <summary>EurekaLog reads and writes its settings in the registry of the user again, as it does by itself.</summary>
/// <remarks>Called once by DRagLint.Core.EurekaLogStarted, on the main thread, when EurekaLog has started.</remarks>
procedure EurekaLogHasStarted;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  EConsts,
  EConfig,
  EDisAsm,
  EThreadsManager;

const
  START_FILE = 'eurekalog-start.ini';
  { not an address of anybody: .invalid is reserved for that. An address at example.com would not count for EurekaLog. }
  NOBODY = 'nobody@drag-lint.invalid';

{ The settings file for the start; '' when it cannot be made. }
function StartFile: string;
var
  Dir: string;
begin
  Dir:= GetEnvironmentVariable('LOCALAPPDATA');
  if Dir = '' then Exit('');
  Dir:= IncludeTrailingPathDelimiter(Dir) + 'drag-lint';
  CreateDirectory(PChar(Dir), nil); { there already = fine; the write below tells }
  Result:= Dir + '\' + START_FILE;
  if not FileExists(Result) and not WritePrivateProfileString(PChar(EIniUserSettingsSection), PChar(EIniUserSettingsEMail), NOBODY, PChar(Result)) then
    Result:= '';
end;

procedure EurekaLogHasStarted;
begin
  SetupConfig(True, EGeneralEurekaLogRegistryKey);
end;

type
  { Notes the place in System.Classes that calls Execute, in the form EurekaLog keeps it. }
  TCallerOfExecute = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TCallerOfExecute.Execute;  // dl:ok exception-escapes-thread@6d8c -- one read of the stack; before the program has begun there is nobody to report to
begin
  _TThreadExecuteRetAddr:= GetAddrByRetAddr(ReturnAddress);
end;

procedure FindCallerOfExecute;
begin
  _InDetectThreadFallbackInc; { EurekaLog leaves the thread alone, as it does with its own }
  try
    try
      var T: TCallerOfExecute:= TCallerOfExecute.Create(False);
      try
        WaitForSingleObject(T.Handle, INFINITE); { however long a full machine takes: ending it early is the fault this unit is for }
      finally
        T.Free;
      end;
    except  // dl:ok try-except-swallowed@84b9 -- the reason stands at the handler
      on EThread do ;  // dl:ok empty-on-handler@9aa2 -- no thread to be had: EurekaLog looks for the place itself, as before
    end;
  finally
    _InDetectThreadFallbackDec;
  end;
end;

procedure UseStartFile;
var
  F: string;
begin
  F:= StartFile;
  if F = '' then Exit;
  ConfigIsRegistry; { EurekaLog sets its default place at the first question; ours must come after that }
  SetupConfig(False, F);
end;

initialization
  UseStartFile;
  FindCallerOfExecute;

end.