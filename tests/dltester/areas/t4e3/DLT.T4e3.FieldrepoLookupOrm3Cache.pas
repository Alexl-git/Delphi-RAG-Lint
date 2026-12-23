unit DLT.T4e3.FieldrepoLookupOrm3Cache;

/// <summary>Twin of run_fieldrepo_lookup_orm3_cache.ps1 : the generated ORM3 server lookup cache unit built into the fixture's DLLookupCacheTests and run on a PRIVATE embedded Firebird 4; 5 checks -> 5 tests.</summary>
/// <remarks>Port of the runner and of the fixture script run_tests.ps1 it calls (local engine copy via TT4eDcc.FirebirdEmbed, FIREBIRD env, own database in the work folder; no server, no network). Every compile goes through the dcc gate (DLT.T4e.Dcc). The ORM3 trees are read, never written. No Firebird 4 install or no ORM3 tree is a red check, never a skip (as in the runner). Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_lookup_orm3_cache.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoLookupOrm3CacheTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3FieldrepoLookupOrm3CacheCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common,
  DLT.T4e3.Orm3Gen;

const
  CHECKS: array[0..4] of string = (
    'LookupOrm3Tests builds (gated dcc)',
    '--emit writes the generated server unit',
    'the server test project builds on the generated unit',
    'DLLookupCacheTests prints a summary line (private embedded Firebird 4)',
    'DLLookupCacheTests: 0 failed and exit 0 on the generated server unit');

function RunOnEmbedded(const pExe, pWork: string; out pSum: string): TDLProcResult;
begin
  Result:= Default(TDLProcResult);
  pSum:= '';
  var Fb: string:= TT4eDcc.FirebirdEmbed(TPath.Combine(pWork, 'fb'));
  if Fb = '' then
  begin
    Result.StdOut:= 'FAIL: no Firebird 4 installed';
    Result.ExitCode:= 1;
    Exit;
  end;
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  TT4e3.Env('FIREBIRD', Fb);
  try
    TDirectory.CreateDirectory(pWork);
    Result:= TT4e3.RunExe(pExe, [Fb, pWork], pWork);
  finally
    TT4e3.Env('FIREBIRD', Saved);
  end;
  pSum:= TT4e3.LastLine(Result.StdOut, '^DLLookupCacheTests: ');
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  var Bin: string:= TDLPaths.Repo('tests\fieldrepo\LookupOrm3Tests.exe');
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_lookuporm3_tests_local.bat', [], '\[dcc\w*\] Error|: error ', '') then
    Exit;
  TT4e3Orm3.StageDlls(Bin);
  TT4e3.RunExe(Bin, ['--emit', TPath.Combine(pWork, 'gen')], pWork);
  if not pSeq.Add(TFile.Exists(TPath.Combine(pWork, 'gen\SERVER\uDLLookupCache_SERVER.PAS')), '--emit did not write the server unit', True) then
    Exit;
  var Sv: string:= TT4e3Orm3.Layout(pWork, False);
  var B: TDLProcResult:= TT4e3Orm3.MsBuildWin64(Sv, 'DLLookupCacheTests.dproj');
  if not pSeq.Add(TT4e3Orm3.LogOk(B.Both), 'server build: ' + Copy(B.Both, Length(B.Both) - 1500, 1500), True) then  // dl:ok large-magic-number@79a3 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
    Exit;
  var Sum: string;
  var R: TDLProcResult:= RunOnEmbedded(TPath.Combine(Sv, 'Win64\Debug\EXE\DLLookupCacheTests.exe'), TPath.Combine(Sv, 'Win64\Debug\run'), Sum);
  if not pSeq.Add(Sum <> '', 'DLLookupCacheTests printed no summary line: ' + R.StdOut, True) then
    Exit;
  pSeq.Add((R.ExitCode = 0) and Sum.Contains(' 0 failed'), '[' + Sum + '] exit=' + IntToStr(R.ExitCode) + ' ' + TT4e3.LastLine(R.StdOut, '^FAIL'));
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3lookuporm3cache');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoLookupOrm3CacheTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoLookupOrm3CacheTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoLookupOrm3CacheTest.T4e3FieldrepoLookupOrm3CacheCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3FieldrepoLookupOrm3CacheCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoLookupOrm3CacheTest);

end.
