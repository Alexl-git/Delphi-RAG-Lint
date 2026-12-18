unit DLT.T170l.Reconcile;

/// <summary>Twin of run_reconcile.ps1 (reconcile-project): on tests\fixtures\reconcile the dry run reports MISSING / EXTRA / STALE units (name stamps _OLD and
/// _YYYYMMDD) and writes nothing; --apply edits a COPY (.dpr / .dproj backups, uHelper and uFoo_OLD added, a second run has 0 missing); --json carries the
/// missing / stale arrays; a brace comment holding ';' in a uses entry survives --apply; with --db the run heals the index (the absent unit and its .dfm get
/// files rows, a coherence line and coherence.incoherent are reported, no backup without --apply); without --db there is no coherence phase and no stray
/// drag-lint.sqlite in the working folder.</summary>
/// <remarks>All 38 checks of the runner, one test case each (the ids are the runner's messages). The fixture is read in place (the dry run writes nothing);
/// every write happens in a scratch folder. Category t170l.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_reconcile.ps1 twin.</summary>
  [TestFixture]
  [Category('t170l')]
  TDLT170lReconcileTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReconcileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T2c4.Common;

/// <summary>Whether a regular expression matches the text (single-line, so . and [\s\S] behave as the runner's -match).</summary>
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roSingleLine]);
end;

/// <summary>stdout followed by stderr, the shape of the runner's 2&gt;&amp;1 | Out-String.</summary>
function Both(const pR: TDLRunResult): string;
begin
  Result:= pR.StdOut + #10 + pR.StdErr;
end;

/// <summary>True when the files table of an index holds a row whose path ends with a name.</summary>
function HasFile(pFx: TC4Fx; const pDb, pNeedle: string): Boolean;
begin
  var R: TTwinRows:= TTwinKit.Sql(pFx, pDb, 'SELECT COUNT(*) AS n FROM files WHERE path LIKE ''%' + pNeedle.Replace('''', '''''') + '''');
  Result:= (R.Count > 0) and (StrToIntDef(R.Cell(0, 'n'), 0) > 0);
end;

const
  CDprojOne = '<?xml version="1.0" encoding="utf-8"?>'#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <ItemGroup>'#10 +
    '    <DCCReference Include="uMain.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10;
  CDprojTwo = '<?xml version="1.0" encoding="utf-8"?>'#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <ItemGroup>'#10 +
    '    <DCCReference Include="uMain.pas"/>'#10'    <DCCReference Include="uForm.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10;

procedure TDLT170lReconcileTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ReconcileCheck');
  var Fx: TC4Fx:= TC4Fx.Create('reconcile');
  try
    var Src: string:= TDLPaths.Repo('tests\fixtures\reconcile');
    var Dpr: string:= TPath.Combine(Src, 'App.dpr');
    var Rep: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Dpr]);
    var T: string:= Both(Rep);
    FRec.Add('reconcile exits 0', Rep.ExitCode = 0, 'exit=' + IntToStr(Rep.ExitCode));
    FRec.Add('missing uHelper', Rx(T, 'MISSING[\s\S]*uHelper'));
    FRec.Add('missing uFoo_OLD', Rx(T, 'MISSING[\s\S]*uFoo_OLD_20230828'));
    FRec.Add('extra uOrphan', Rx(T, 'EXTRA[\s\S]*uOrphan'));
    FRec.Add('stale uFoo_OLD', Rx(T, 'STALE[\s\S]*uFoo_OLD_20230828'));
    FRec.Add('stale names using unit', Rx(T, 'uFoo_OLD_20230828.*uHelper'));
    FRec.Add('dry-run wrote nothing', not TFile.Exists(Dpr + '.bak'));
    FRec.Add('stale uData_20240101', Rx(T, 'STALE[\s\S]*uData_20240101'));

    // --apply on a temp copy
    Fx.CopyFixture('tests\fixtures\reconcile', 'w');
    var Ap: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Fx.P('w\App.dpr'), '--apply']);
    FRec.Add('apply exits 0', Ap.ExitCode = 0, 'exit=' + IntToStr(Ap.ExitCode));
    FRec.Add('dpr backup made', TFile.Exists(Fx.P('w\App.dpr.bak')));
    FRec.Add('dproj backup made', TFile.Exists(Fx.P('w\App.dproj.bak')));
    var DprText: string:= Fx.Text('w\App.dpr');
    FRec.Add('dpr now has uHelper', Rx(DprText, 'uHelper\s+in\s+''uHelper\.pas'''));
    FRec.Add('dpr now has uFoo_OLD', Rx(DprText, 'uFoo_OLD_20230828\s+in\s+''uFoo_OLD_20230828\.pas'''));
    FRec.Add('dproj has uHelper ref', Rx(Fx.Text('w\App.dproj'), 'DCCReference Include="uHelper\.pas"'));
    var T2: string:= Both(TTwinKit.Eng(Fx, ['reconcile-project', Fx.P('w\App.dpr')]));
    FRec.Add('reapply 0 missing', Rx(T2, 'MISSING \(0\)'));
    FRec.Add('uOrphan untouched', Rx(T2, 'EXTRA[\s\S]*uOrphan'));

    // --json (stdout only)
    var J: string:= TTwinKit.Eng(Fx, ['reconcile-project', Dpr, '--json']).StdOut;
    FRec.Add('json has missing array', Rx(J, '"missing"\s*:\s*\['));
    FRec.Add('json has stale array', Rx(J, '"stale"\s*:\s*\['));
    var JV: TJSONValue:= TJSONObject.ParseJSONValue(J);
    FRec.Add('json parses', JV <> nil);
    JV.Free;

    // brace comment with ';' in a uses entry
    Fx.Put('b\BraceApp.dpr', 'program BraceApp;'#10#10'uses'#10'  uMain in ''uMain.pas'' {Form: TBar; note};'#10#10'begin'#10'end.'#10);
    Fx.Put('b\BraceApp.dproj', CDprojOne);
    for var N: string in ['uMain.pas', 'uHelper.pas', 'uFoo_OLD_20230828.pas', 'uData_20240101.pas'] do
      TFile.Copy(TPath.Combine(Src, N), Fx.P('b\' + N), True);
    var Br: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Fx.P('b\BraceApp.dpr'), '--apply']);
    FRec.Add('brace-comment apply exits 0', Br.ExitCode = 0, 'exit=' + IntToStr(Br.ExitCode));
    var After: string:= Fx.Text('b\BraceApp.dpr');
    FRec.Add('brace comment intact', Rx(After, '\{Form: TBar; note\}'));
    FRec.Add('brace test: uHelper added', Rx(After, 'uHelper\s+in\s+''uHelper\.pas'''));
    FRec.Add('brace comment not split', Rx(After, '\{Form: TBar; note\}'));

    // coherence: --db heals the index without editing the .dpr
    Fx.Put('c\App.dpr', 'program App;'#10#10'uses'#10'  uMain in ''uMain.pas'','#10'  uForm in ''uForm.pas'';'#10#10'begin'#10'end.'#10);
    Fx.Put('c\uMain.pas', 'unit uMain;'#10'interface'#10'uses uForm;'#10'implementation'#10'end.'#10);
    Fx.Put('c\uForm.pas', 'unit uForm;'#10'interface'#10'implementation'#10'end.'#10);
    Fx.Put('c\uForm.dfm', 'object frmForm: TfrmForm'#10'  Left = 0'#10'  Top = 0'#10'end'#10);
    Fx.Put('c\App.dproj', CDprojTwo);
    var Cdb: string:= Fx.P('c\cohere.sqlite');
    var Cdb2: string:= Fx.P('c\cohere2.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('c\uMain.pas'), '--db', Cdb]);
    TTwinKit.Eng(Fx, ['index', Fx.P('c\uMain.pas'), '--db', Cdb2]);
    FRec.Add('coh: uForm.pas absent pre-reconcile', not HasFile(Fx, Cdb, 'uForm.pas'));
    FRec.Add('coh: uForm.dfm absent pre-reconcile', not HasFile(Fx, Cdb, 'uForm.dfm'));
    FRec.Add('coh: uMain.pas present pre-reconcile', HasFile(Fx, Cdb, 'uMain.pas'));
    var Ct: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Fx.P('c\App.dpr'), '--db', Cdb]);
    FRec.Add('coh: reconcile --db exits 0', Ct.ExitCode = 0, 'exit=' + IntToStr(Ct.ExitCode));
    FRec.Add('coh: coherence line incoherent>=1', Rx(Ct.StdOut, 'coherence:.*incoherent=[1-9]'));
    FRec.Add('coh: uForm.pas now indexed', HasFile(Fx, Cdb, 'uForm.pas'));
    FRec.Add('coh: uForm.dfm now indexed', HasFile(Fx, Cdb, 'uForm.dfm'));
    FRec.Add('coh: uMain.pas still indexed', HasFile(Fx, Cdb, 'uMain.pas'));
    FRec.Add('coh: no App.dpr.bak (no --apply)', not TFile.Exists(Fx.P('c\App.dpr.bak')));
    var CJ: string:= TTwinKit.Eng(Fx, ['reconcile-project', Fx.P('c\App.dpr'), '--db', Cdb2, '--json']).StdOut;
    var CV: TJSONValue:= TJSONObject.ParseJSONValue(CJ);
    try
      FRec.Add('coh: --json parses as one object', (CV <> nil) and (CV is TJSONObject));
      var Inc: TJSONValue:= nil;
      if CV <> nil then
        Inc:= CV.FindValue('coherence.incoherent');
      FRec.Add('coh: json coherence.incoherent>=1', (Inc <> nil) and (StrToIntDef(Inc.Value, 0) >= 1));
      FRec.Add('coh: json still has missing/stale', (CV <> nil) and (CV.FindValue('missing') <> nil) and (CV.FindValue('stale') <> nil));
    finally
      CV.Free;
    end;

    // no --db: no coherence phase, no stray drag-lint.sqlite in the cwd
    TDirectory.CreateDirectory(Fx.P('nodb'));
    Fx.Cwd:= Fx.P('nodb');
    var Nd: TDLRunResult:= TTwinKit.Eng(Fx, ['reconcile-project', Dpr]);
    FRec.Add('no-db: exits 0', Nd.ExitCode = 0, 'exit=' + IntToStr(Nd.ExitCode));
    FRec.Add('no-db: no coherence line', not Rx(Nd.StdOut, 'coherence:'));
    FRec.Add('no-db: no stray drag-lint.sqlite', not TFile.Exists(Fx.P('nodb\drag-lint.sqlite')));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170lReconcileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170lReconcileTest.T1ReconcileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReconcileCheck', [    'reconcile exits 0', 'missing uHelper',
    'missing uFoo_OLD', 'extra uOrphan',
    'stale uFoo_OLD', 'stale names using unit',
    'dry-run wrote nothing', 'stale uData_20240101',
    'apply exits 0', 'dpr backup made',
    'dproj backup made', 'dpr now has uHelper',
    'dpr now has uFoo_OLD', 'dproj has uHelper ref',
    'reapply 0 missing', 'uOrphan untouched',
    'json has missing array', 'json has stale array',
    'json parses', 'brace-comment apply exits 0',
    'brace comment intact', 'brace test: uHelper added',
    'brace comment not split', 'coh: uForm.pas absent pre-reconcile',
    'coh: uForm.dfm absent pre-reconcile', 'coh: uMain.pas present pre-reconcile',
    'coh: reconcile --db exits 0', 'coh: coherence line incoherent>=1',
    'coh: uForm.pas now indexed', 'coh: uForm.dfm now indexed',
    'coh: uMain.pas still indexed', 'coh: no App.dpr.bak (no --apply)',
    'coh: --json parses as one object', 'coh: json coherence.incoherent>=1',
    'coh: json still has missing/stale', 'no-db: exits 0',
    'no-db: no coherence line', 'no-db: no stray drag-lint.sqlite']);

  TDUnitX.RegisterTestFixture(TDLT170lReconcileTest);

end.