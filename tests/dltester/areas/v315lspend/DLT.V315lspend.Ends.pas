unit DLT.V315lspend.Ends;

/// <summary>2.15 LSPEND315: no thread of the engine is left alone when the RTL frees its memory.</summary>
/// <remarks>Category v315lspend. The engine runs under this test as its debugger. The n-th thread that starts in the engine's own code is stopped
/// before its first step and let go when the main thread is about to leave the process (kernel32 ExitProcess), which is after the end of the RTL.
/// A program that comes to that point with the thread still held is red: the thread takes its first step in freed memory. A repaired one has waited
/// in vain and ends itself without the end of the RTL. A thread somebody waits for without a limit is let go after HELD_RELEASE_MS (DLT.HeldThread).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Held threads at the end of the engine.</summary>
  [TestFixture]
  [Category('v315lspend')]
  TDLTV315lspendEndsTest = class
  strict private
    FFx: TC4Fx;
    procedure HoldEach(const AArgs: string; AMin: Integer);
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The two byte pumps of `lsp --proxy`: the server ends at once, the client keeps its end open.</summary>
    [Test] procedure Proxy_Pumps;
    /// <summary>The listeners of the control channel and of the heartbeat of a verb.</summary>
    [Test] procedure Control_Listeners;
    /// <summary>The reader of a data module that stands in a read nobody can call off.</summary>
    [Test] procedure Module_Reader;

  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.HeldThread,
  DLT.Companions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4e7.Common;

const
  MOST       = 6;     { more threads than any of these verbs starts }

procedure TDLTV315lspendEndsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v315lspends');
  FFx.Put('uEnd.pas', 'unit uEnd;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
end;

procedure TDLTV315lspendEndsTest.TearDownFixture;
begin
  FFx.Free;
end;

{ Holds one thread after the other, each in a run of its own; AMin = so many there are at least. }
procedure TDLTV315lspendEndsTest.HoldEach(const AArgs: string; AMin: Integer);
begin
  if TDLCompanions.EngineIs32Bit then Assert.Pass('SKIP: this debugger stops a 64-bit engine only, kernel32 of a 32-bit process is at another address');
  var Red: TArray<string>:= nil;
  var All: TArray<string>:= nil;
  var Count: Integer:= 0;
  var Free_: TDLHeldRun:= RunHeld(TT3.Exe, AArgs, FFx.Work, 0);
  Assert.IsTrue((Free_.Ms < HELD_RELEASE_MS) and not Free_.LeftAlone, 'without a held thread: ' + Free_.Text);
  for var N: Integer:= 1 to MOST do
  begin
    var Run: TDLHeldRun:= RunHeld(TT3.Exe, AArgs, FFx.Work, N);
    All:= All + [Format('%d: %s', [N, Run.Text])];
    if not Run.Held then Break;
    Inc(Count);
    if Run.LeftAlone or Run.Crashed or (Run.ExitCode <> Free_.ExitCode) then Red:= Red + [All[High(All)]];
  end;
  Assert.IsTrue(Count >= AMin, 'the test held too few threads: ' + string.Join(#13#10, All));
  Assert.AreEqual('', string.Join(#13#10, Red), 'left alone at the end, or another exit code than ' + IntToStr(Free_.ExitCode) + ': ' + string.Join(#13#10, All));
end;

procedure TDLTV315lspendEndsTest.Proxy_Pumps;
begin
  HoldEach('lsp --proxy --delphi-lsp "' + TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe') + '"', 2);
end;

procedure TDLTV315lspendEndsTest.Control_Listeners;
begin
  HoldEach('lint-all --db "' + TT4fDb.Guard(FFx.P('none.sqlite')) + '"', 1);
end;

procedure TDLTV315lspendEndsTest.Module_Reader;
begin
  var OutDir: string:= FFx.P('held');
  var Exe: string:= OutDir + '\HeldReader.exe';
  var Build: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\pipemod'), 'HeldReader.dpr', '', OutDir);
  Assert.IsTrue(TFile.Exists(Exe), TT4e7.Tail(Build.StdOut, 6));
  var Run: TDLProcResult:= TDLProcess.Run(Exe, [], OutDir);
  Assert.AreEqual('', Run.StdOut.Trim, 'the reader was still there when the RTL had ended; exit ' + IntToStr(Run.ExitCode));
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;


initialization
  TDUnitX.RegisterTestFixture(TDLTV315lspendEndsTest);

end.
