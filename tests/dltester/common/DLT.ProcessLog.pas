unit DLT.ProcessLog;

/// <summary>Writes down every program a tester started: how long it ran and how much processor time it and its children used.</summary>
/// <remarks>Off unless DLTESTER_PROCESS_LOG names a folder. Each tester writes its own file there, processes-PID.tsv: first a line TESTER with its command
/// line, then a line RUN for each program TDLProcess.Run waited for and a line ASYNC for each TDLAsyncProcess, at the end a line SELF with the processor time
/// of the tester itself. It answers what a long test area does with its time: engine starts, index builds, compilers, or waiting. Thread-safe.</remarks>

interface

uses
  Winapi.Windows;

const
  /// <summary>The environment variable with the folder.</summary>
  PROCESS_LOG_ENV = 'DLTESTER_PROCESS_LOG';

type
  /// <summary>The log of started programs.</summary>
  TDLProcessLog = class
  public
    /// <summary>The variable names a folder.</summary>
    /// <returns>True when lines are written.</returns>
    class function Active: Boolean; static;
    /// <summary>Processor time of a job: its programs that run and those that ended, grandchildren included.</summary>
    /// <param name="pJob">Handle of the job object.</param>
    /// <returns>Kernel and user time in milliseconds; 0 when Windows does not tell.</returns>
    class function JobCpuMs(pJob: THandle): Int64; static;
    /// <summary>Writes one program.</summary>
    /// <param name="pKind">RUN or ASYNC.</param>
    /// <param name="pJob">Its job, still open.</param>
    /// <param name="pElapsedMs">How long it ran.</param>
    /// <param name="pCommandLine">Its command line.</param>
    /// <remarks>Does nothing when the log is off. A line that cannot be written is left out: a log never makes a test red.</remarks>
    class procedure Add(const pKind: string; pJob: THandle; pElapsedMs: Int64; const pCommandLine: string); static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  System.SysUtils;

const
  JOB_BASIC_ACCOUNTING_CLASS = 1;
  TICKS_PER_MS = 10_000; { Windows counts processor time in 100 ns }
  HIGH_BITS = 32;

type
  TJobAccounting = record
    TotalUserTime, TotalKernelTime, PeriodUserTime, PeriodKernelTime: Int64;
    PageFaults, Processes, ActiveProcesses, TerminatedProcesses: DWORD;
  end;

function QueryInformationJobObject(hJob: THandle; pClass: Integer; pInfo: Pointer; pLength: DWORD; pReturned: PDWORD): BOOL; stdcall; external kernel32;

var
  GLock: TCriticalSection;
  GOpened: Boolean;

function LogFile: string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable(PROCESS_LOG_ENV), Format('processes-%d.tsv', [GetCurrentProcessId]));
end;

procedure Append(const pLine: string);
begin
  GLock.Enter;
  try
    try
      if not GOpened then
      begin
        ForceDirectories(GetEnvironmentVariable(PROCESS_LOG_ENV));
        GOpened:= True;
        TFile.AppendAllText(LogFile, 'TESTER'#9'0'#9'0'#9 + string(GetCommandLine) + sLineBreak, TEncoding.UTF8);
      end;
      TFile.AppendAllText(LogFile, pLine + sLineBreak, TEncoding.UTF8);
    except
      on EStreamError do GOpened:= True;   // a full disk or a folder that is gone: the test goes on without the line
      on EInOutError do GOpened:= True;
    end;
  finally
    GLock.Leave;
  end;
end;

class function TDLProcessLog.Active: Boolean;
begin
  Result:= GetEnvironmentVariable(PROCESS_LOG_ENV) <> '';
end;

class function TDLProcessLog.JobCpuMs(pJob: THandle): Int64;
begin
  var Info: TJobAccounting:= Default(TJobAccounting);
  if not QueryInformationJobObject(pJob, JOB_BASIC_ACCOUNTING_CLASS, @Info, SizeOf(Info), nil) then Exit(0);
  Result:= (Info.TotalUserTime + Info.TotalKernelTime) div TICKS_PER_MS;
end;

class procedure TDLProcessLog.Add(const pKind: string; pJob: THandle; pElapsedMs: Int64; const pCommandLine: string);
begin
  if not Active then Exit;
  var OneLine: string:= pCommandLine.Replace(#9, ' ').Replace(#13, ' ').Replace(#10, ' ');
  Append(Format('%s'#9'%d'#9'%d'#9'%s', [pKind, pElapsedMs, JobCpuMs(pJob), OneLine]));
end;

{ The tester itself: the engine-host mode and the checks run in it. }
procedure AddSelf;
begin
  var Created, Exited, Kernel, User: TFileTime;
  if not GetProcessTimes(GetCurrentProcess, Created, Exited, Kernel, User) then Exit;
  var Ticks: Int64:= ((Int64(Kernel.dwHighDateTime) + User.dwHighDateTime) shl HIGH_BITS) + Kernel.dwLowDateTime + User.dwLowDateTime;
  Append(Format('SELF'#9'0'#9'%d'#9, [Ticks div TICKS_PER_MS]));
end;

initialization
  GLock:= TCriticalSection.Create;

finalization
  if TDLProcessLog.Active and GOpened then AddSelf;
  FreeAndNil(GLock);

end.
