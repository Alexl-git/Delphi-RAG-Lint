unit DLT.Ps2606a.FeatureGenEnsure;

/// <summary>EnsureFeatureGen under parallel callers (INTPS26): battery shards that find featuregen.exe stale at the same time must share ONE rebuild, and none may get a half-written exe.</summary>
/// <remarks>The build is a stub on a scratch checkout: it writes the exe in two halves with a pause between them, as a linker does. Threads stand for the shards; the mutex is a named one, so it holds between processes the same way.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Parallel and failure behaviour of DLT.T4e.FeatureGen.</summary>
  [TestFixture]
  [Category('ps2606a')]
  TDLPs2606aFeatureGenEnsureTest = class
  public
    /// <summary>Four callers on a missing exe: one build, and every caller reads the complete exe.</summary>
    [Test] procedure ParallelCallers_ShareOneRebuild;
    /// <summary>A build that reports an error raises and names the reason for the rebuild.</summary>
    [Test] procedure FailedBuild_Raises;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  DLT.T2c4.Common,
  DLT.T4e.FeatureGen;

const
  CALLERS = 4;
  HALF_MS = 400;
  FG_REL = 'src\tools\featuregen\';
  WHOLE = 'first half, second half';

/// <summary>One caller thread: stores the exe text it got, or the exception text, in pSeen^.</summary>
function Caller(const pRoot: string; const pBuild: TFunc<string>; pSeen: PString): TThread;
begin
  Result:= TThread.CreateAnonymousThread(
    procedure
    begin
      try
        pSeen^:= TFile.ReadAllText(EnsureFeatureGen(pRoot, pBuild));
      except
        on E: Exception do pSeen^:= E.ClassName + ': ' + E.Message;
      end;
    end);
  Result.FreeOnTerminate:= False;
end;

procedure TDLPs2606aFeatureGenEnsureTest.ParallelCallers_ShareOneRebuild;
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2606a-ensure');
  try
    Fx.Put('repo\' + FG_REL + 'x.pas', 'unit x;'#13#10);
    var Exe: string:= Fx.P('repo\' + FG_REL + 'featuregen.exe');
    var Builds: Integer:= 0;
    var Build: TFunc<string>:=
      function: string
      begin
        TInterlocked.Increment(Builds);
        TFile.WriteAllText(Exe, 'first half');
        Sleep(HALF_MS);
        TFile.WriteAllText(Exe, WHOLE);
        Result:= 'BUILD_EXITCODE=0';
      end;
    var Seen: TArray<string>;
    SetLength(Seen, CALLERS);
    var Threads: TArray<TThread>:= [];
    try
      for var I: Integer:= 0 to CALLERS - 1 do
      begin
        Threads:= Threads + [Caller(Fx.P('repo'), Build, @Seen[I])];
        Threads[I].Start;
        Sleep(HALF_MS div CALLERS); // the later callers arrive while the first one is between its two halves
      end;
    finally
      for var T: TThread in Threads do
      begin
        T.WaitFor;
        T.Free;
      end;
    end;
    Assert.AreEqual(1, Builds, 'number of rebuilds');
    for var S: string in Seen do Assert.AreEqual(WHOLE, S, 'what a caller read from the exe it got');
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2606aFeatureGenEnsureTest.FailedBuild_Raises;
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2606a-ensure-red');
  try
    Fx.Put('repo\' + FG_REL + 'x.pas', 'unit x;'#13#10);
    var Said: string:= '';
    try
      EnsureFeatureGen(Fx.P('repo'), function: string begin Result:= '[dcc64 Error] x.pas(1): E2029'#13#10'BUILD_EXITCODE=1' end);
    except
      on E: EFileNotFoundException do Said:= E.Message;
    end;
    Assert.Contains(Said, 'featuregen.exe is missing');
    Assert.Contains(Said, 'FAILED');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPs2606aFeatureGenEnsureTest);

end.