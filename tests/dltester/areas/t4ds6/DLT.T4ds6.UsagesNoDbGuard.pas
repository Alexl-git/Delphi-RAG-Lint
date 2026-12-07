unit DLT.T4ds6.UsagesNoDbGuard;

/// <summary>Twin of run_usages_no_db_guard.ps1: `usages --name X` with NO resolvable database fails loudly (exit 2, "database not found") like `query find-callers`; with --db it answers; find-callers with no --db is "database not found" beside an exe with no manifest and answers from the manifest beside an exe that has one.</summary>
/// <remarks>All 8 checks (1:1). Hermetic engine copy (no machine drag-lint.json), as the runner's Get-HermeticEngine; the "bare" exe is a private copy of it with its DLLs in a scratch folder. Spawned engines, stdout and stderr merged. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_no_db_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6UsagesNoDbGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsagesNoDbGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

procedure TDLT4ds6UsagesNoDbGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6nodbguard');
  try
    Fx.Put('src\uUsg.pas', TT46.Fix('uUsg.pas.txt'));
    var Db: string:= Fx.P('u.sqlite');
    var Code: Integer:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db], True).ExitCode;
    FRec.Add('fixture index built', (Code = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Code));
    TDirectory.CreateDirectory(Fx.P('cwd'));
    Fx.Cwd:= Fx.P('cwd');
    var R1: TDLProcResult:= TT3.Go(Fx, ['usages', '--name', 'Callee'], True);
    var O1: string:= R1.Both;
    FRec.Add('1 usages without a database exits 2', R1.ExitCode = 2, 'exit=' + IntToStr(R1.ExitCode));
    FRec.Add('1 usages names the missing database', C4Rx(O1, 'database not found'), O1);
    FRec.Add('1 usages prints no zero summary', not C4Rx(O1, 'calls:\s*0'), O1);
    var R2: TDLProcResult:= TT3.Go(Fx, ['usages', '--name', 'Callee', '--db', Db], True);
    FRec.Add('2 CONTROL usages with --db exits 0', R2.ExitCode = 0, 'exit=' + IntToStr(R2.ExitCode));
    FRec.Add('2 CONTROL usages with --db finds the call', C4Rx(R2.Both, 'calls:\s*[1-9]'), R2.Both);
    var Bare: string:= Fx.P('bare');
    TDirectory.CreateDirectory(Bare);
    var HDir: string:= ExtractFileDir(TT3.HermeticExe);
    for var F: string in TDirectory.GetFiles(HDir) do
      if SameText(ExtractFileName(F), 'drag-lint.exe') or SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileExt(F), '.castlib') then
        TFile.Copy(F, TPath.Combine(Bare, ExtractFileName(F)), True);
    var BareExe: string:= TPath.Combine(Bare, 'drag-lint.exe');
    var O3: string:= TDLProcess.Run(BareExe, ['query', 'find-callers', '--name', 'Callee'], Fx.Cwd).Both;
    FRec.Add('3 CONTROL find-callers with no manifest also says database not found', C4Rx(O3, 'database not found'), O3);
    Fx.Put('bare\drag-lint.json', '{"indexes":{"sections":[{"name":"Fix","include":["' + Fx.P('src').Replace('\', '\\') + '"],"db":"' + Db.Replace('\', '\\') + '"}]}}');
    var R4: TDLProcResult:= TDLProcess.Run(BareExe, ['query', 'find-callers', '--name', 'Callee'], Fx.Cwd);
    FRec.Add('4 CONTROL find-callers with a manifest answers without --db', (R4.ExitCode = 0) and C4Rx(R4.Both, 'Caller'), Format('exit=%d %s', [R4.ExitCode, R4.Both]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6UsagesNoDbGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6UsagesNoDbGuardTest.T1UsagesNoDbGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesNoDbGuardCheck', ['fixture index built',
    '1 usages without a database exits 2',
    '1 usages names the missing database',
    '1 usages prints no zero summary',
    '2 CONTROL usages with --db exits 0',
    '2 CONTROL usages with --db finds the call',
    '3 CONTROL find-callers with no manifest also says database not found',
    '4 CONTROL find-callers with a manifest answers without --db']);
  TDUnitX.RegisterTestFixture(TDLT4ds6UsagesNoDbGuardTest);

end.
