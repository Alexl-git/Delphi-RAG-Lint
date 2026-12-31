unit DLT.AsyncProc.ProcessLog;

/// <summary>Tests of TDLProcessLog (common\DLT.ProcessLog.pas): the log names every program, with the processor time of its children, and stays off without the variable.</summary>
/// <remarks>The variable is that of the whole process: the tests put the value back that they found. Category asyncproc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLProcessLog tests.</summary>
  [TestFixture]
  [Category('asyncproc')]
  TDLProcessLogTest = class
  public
    /// <summary>A program run with Run and one started with TDLAsyncProcess each leave one line with kind and command line.</summary>
    [Test] procedure EachProgramLeavesALine;
    /// <summary>The processor time of a grandchild counts for the program that started it.</summary>
    [Test] procedure ChildrenCount;
    /// <summary>Without the variable nothing is written.</summary>
    [Test] procedure OffWithoutTheVariable;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLT.Process,
  DLT.ProcessLog,
  DLT.WorkDir;

const
  LONG_MS = 60_000;
  BUSY_MS = 200;    // what the long loop of ChildrenCount uses at least more than the short one; the computer decides, 680 to 3600 are usual
  COLUMN_CPU = 2;
  COLUMNS = 4;

{ Runs pWork with the log in a folder of its own; the lines this process wrote there. }
function Logged(const pWork: TProc): TArray<string>;
begin
  var Dir: string:= TDLWorkDir.New('processlog');
  var Before: string:= GetEnvironmentVariable(PROCESS_LOG_ENV);
  SetEnvironmentVariable(PROCESS_LOG_ENV, PChar(Dir));
  try
    pWork();
  finally
    SetEnvironmentVariable(PROCESS_LOG_ENV, if Before = '' then nil else PChar(Before));
  end;
  Result:= TDLWorkDir.ReadShared(TPath.Combine(Dir, Format('processes-%d.tsv', [GetCurrentProcessId]))).Split([sLineBreak], TStringSplitOptions.ExcludeEmpty);
end;

function LineWith(const pLines: TArray<string>; const pKind, pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if L.StartsWith(pKind + #9) and L.Contains(pText) then
    begin
      Assert.IsNull(Pointer(Result), 'two lines with ' + pText);
      Result:= L.Split([#9]);
    end;
  Assert.AreEqual(COLUMNS, Integer(Length(Result)), 'a line ' + pKind + ' with ' + pText + ' in: ' + string.Join(' / ', pLines));
end;

procedure TDLProcessLogTest.EachProgramLeavesALine;
begin
  var Lines: TArray<string>:= Logged(procedure
    begin
      TDLProcess.Run('cmd.exe', ['/c', 'echo plog-run']);
      var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', 'echo plog-async']);
      try
        Assert.IsTrue(P.WaitFor(LONG_MS), 'ends in time');
      finally
        P.Free;
      end;
    end);
  LineWith(Lines, 'RUN', 'plog-run');
  LineWith(Lines, 'ASYNC', 'plog-async');
end;

procedure TDLProcessLogTest.ChildrenCount;
begin
  var Lines: TArray<string>:= Logged(procedure
    begin
      TDLProcess.Run('cmd.exe', ['/c', 'cmd.exe /c for /L %i in (1,1,1) do @rem plog-short']);
      TDLProcess.Run('cmd.exe', ['/c', 'cmd.exe /c for /L %i in (1,1,1200000) do @rem plog-busy']);
    end);
  var Short: Integer:= LineWith(Lines, 'RUN', 'plog-short')[COLUMN_CPU].ToInteger;
  var Busy: Integer:= LineWith(Lines, 'RUN', 'plog-busy')[COLUMN_CPU].ToInteger;
  Assert.IsTrue(Busy >= Short + BUSY_MS, Format('the work of the inner cmd.exe counted: %d ms, without work %d ms', [Busy, Short]));
end;

procedure TDLProcessLogTest.OffWithoutTheVariable;
begin
  var Before: string:= GetEnvironmentVariable(PROCESS_LOG_ENV);
  SetEnvironmentVariable(PROCESS_LOG_ENV, nil);
  try
    Assert.IsFalse(TDLProcessLog.Active);
    TDLProcess.Run('cmd.exe', ['/c', 'echo plog-off']);
    Assert.IsFalse(TFile.Exists(Format('processes-%d.tsv', [GetCurrentProcessId])), 'no file in the current folder');
  finally
    if Before <> '' then SetEnvironmentVariable(PROCESS_LOG_ENV, PChar(Before));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLProcessLogTest);

end.
