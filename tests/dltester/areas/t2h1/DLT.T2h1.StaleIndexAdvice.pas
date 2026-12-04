unit DLT.T2h1.StaleIndexAdvice;

/// <summary>The engine does not advise a command it refuses: a folder into a PROJECT database is refused (exit 2), a folder into a LIBRARY database is allowed, --resolve-only and a single-FILE target are exempt and do not restamp scan_type, and the staleness note advises `index --project` for a project database and the folder form for a library one.</summary>
/// <remarks>Twin of tests\autotest\run_stale_index_advice_is_runnable.ps1 (13 tests, same expectations). Both databases are built in place by the runs (never copied: the scan_type stamp can live in the -wal sidecar). The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stale_index_advice_is_runnable.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1StaleIndexAdviceTest = class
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
    procedure H1StaleIndexAdviceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2h1.Common;

function StaleNote(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var R: TDLProcResult:= TT2h.Child(pFx, ['query', '--name', 'AlphaGo', '--db', pDb]);
  for var L: string in R.Both.Split([#10]) do
    if C4Rx(L, 'Answers may be stale') then
      Result:= Result + L.Trim + ' ';
  Result:= Result.Trim;
end;

procedure TDLT2h1StaleIndexAdviceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hstale');
  try
    Fx.Put('src\uAlpha.pas', 'unit uAlpha;'#10'interface'#10'procedure AlphaGo;'#10'implementation'#10'procedure AlphaGo; begin end;'#10'end.'#10);
    Fx.Put('src\uBeta.pas', 'unit uBeta;'#10'interface'#10'procedure BetaGo;'#10'implementation'#10'uses uAlpha;'#10'procedure BetaGo; begin AlphaGo; end;'#10'end.'#10);
    Fx.Put('src\uLoose.pas', 'unit uLoose;'#10'interface'#10'procedure LooseGo;'#10'implementation'#10'procedure LooseGo; begin end;'#10'end.'#10);
    Fx.Put('src\Demo.dpr', 'program Demo;'#10'uses uAlpha in ''uAlpha.pas'', uBeta in ''uBeta.pas'';'#10'begin'#10'  BetaGo;'#10'end.'#10);
    var Src: string:= Fx.P('src');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\Demo.dpr'), '--db', ProjDb]);
    FRec.Add('s1', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['index', Src, '--db', LibDb]);
    FRec.Add('s2', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['index', Src, '--db', ProjDb]);
    FRec.Add('A', (R.Code = 2) and C4Rx(R.Out, 'refusing to index a FOLDER'), 'folder into a PROJECT db not refused: exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['index', Src, '--db', LibDb]);
    FRec.Add('B', (R.Code = 0) and not C4Rx(R.Out, 'refusing to index a FOLDER'), 'folder into a LIBRARY db not allowed: exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['index', Src, '--db', ProjDb, '--resolve-only']);
    FRec.Add('C', (R.Code = 0) and not C4Rx(R.Out, 'refusing to index a FOLDER'), '--resolve-only into a PROJECT db refused: exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['index', Src, '--db', ProjDb]);
    FRec.Add('C2', (R.Code = 2) and C4Rx(R.Out, 'refusing to index a FOLDER'), 'scan_type restamped by --resolve-only: exit=' + IntToStr(R.Code) + ' ' + R.Out);
    Sleep(1100);  // dl:ok large-magic-number@5b20, magic-literal@5b20 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    Fx.Put('src\uAlpha.pas', 'unit uAlpha;'#10'interface'#10'procedure AlphaGo;'#10'procedure AlphaTwo;'#10'implementation'#10 +
      'procedure AlphaGo; begin end;'#10'procedure AlphaTwo; begin end;'#10'end.'#10);
    var PNote: string:= StaleNote(Fx, ProjDb);
    var LNote: string:= StaleNote(Fx, LibDb);
    FRec.Add('s3', PNote <> '', 'no staleness note for the project db');
    FRec.Add('s4', LNote <> '', 'no staleness note for the library db');
    FRec.Add('D1', C4Rx(PNote, 'index --project'), 'project note: ' + PNote);
    FRec.Add('D2', not C4Rx(PNote, 'index <dir>'), 'project note advises the folder form: ' + PNote);
    FRec.Add('E', C4Rx(LNote, 'index <dir>'), 'library note: ' + LNote);
    R:= Fx.Run(['index', Fx.P('src\uAlpha.pas'), '--db', ProjDb]);
    FRec.Add('F', (R.Code = 0) and not C4Rx(R.Out, 'refusing to index a FOLDER'), 'single FILE into a PROJECT db: exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['index', Src, '--db', ProjDb]);
    FRec.Add('F2', (R.Code = 2) and C4Rx(R.Out, 'refusing to index a FOLDER'), 'scan_type restamped by a single-FILE index: exit=' + IntToStr(R.Code) + ' ' + R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1StaleIndexAdviceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1StaleIndexAdviceTest.H1StaleIndexAdviceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1StaleIndexAdviceCheck', ['s1', 's2', 'A', 'B', 'C', 'C2', 's3', 's4', 'D1', 'D2', 'E', 'F', 'F2']);
  TDUnitX.RegisterTestFixture(TDLT2h1StaleIndexAdviceTest);

end.
