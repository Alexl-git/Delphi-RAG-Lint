unit DLT.T4fs9.ResolveDbsInUncovered;

/// <summary>Twin of run_resolve_dbs_in_uncovered.ps1: `resolve-dbs --in &lt;file&gt;` must SAY so when no index covers the file (B-20): stdout stays the DB list (empty, or [] with --json), the exit code stays 0 and the explanation goes to STDERR. Arms A (uncovered), B (uncovered --json), C / D (positive controls: covered, covered --json), E (X-10: the config covers the file but its index is not built: the DB path is still printed, a NOTE names file and DB), F (positive control: once the DB file exists, no "not built" note).</summary>
/// <remarks>Twin of run_resolve_dbs_in_uncovered.ps1. 12 checks, 1:1 with the runner (3 + 2 + 2 + 2 + 2 + 1). Every call is a spawn of the hermetic engine copy with --config naming a private manifest in the scratch folder; stdout and stderr are trimmed apart as the runner's Out / Err. No real database. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_dbs_in_uncovered.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9ResolveDbsInUncoveredTest = class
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
    procedure T1ResolveDbsInUncoveredCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>The runner's Invoke-In result.</summary>
  TInRun = record
    Exit: Integer;
    Out: string;
    Err: string;
  end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

function EndsApp(const pText: string): Boolean;
begin
  Result:= pText.EndsWith('App.sqlite', True);
end;

procedure TDLT4fs9ResolveDbsInUncoveredTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-resdbs');
  try
    Fx.Put('cov\App.dproj', '<Project/>');
    Fx.Put('cov\A.pas', 'unit A;');
    Fx.Put('other\B.pas', 'unit B;');
    var Esc: string:= Fx.Work.Replace('\', '\\');
    var Cfg: string:= Fx.P('m.json');
    Fx.Put('m.json', '{"indexes":{"outDir":"' + Esc + '\\out","sections":[{"name":"Cov","include":["' + Esc + '\\cov\\App.dproj"]}]}}');  // dl:ok hardcoded-absolute-path@5e49 -- REVIEWED 2026-12-09 DTEST4F: fixture text or an installed Firebird 4 the runner copies files FROM (read only), no filesystem operation on it
    var InvokeIn: TFunc<string, Boolean, TInRun>:= function(pFile: string; pJson: Boolean): TInRun
      begin
        var A: TArray<string>:= ['resolve-dbs', '--in', pFile, '--config', Cfg];
        if pJson then
          A:= A + ['--json'];
        var R: TDLProcResult:= TT3.Go(Fx, A, True);
        Result.Exit:= R.ExitCode;
        Result.Out:= R.StdOut.Trim;
        Result.Err:= R.StdErr.Trim;
      end;
    var Uncovered: string:= Fx.P('other\B.pas');
    var Covered: string:= Fx.P('cov\A.pas');
    var NotePat: string:= 'NOTE: no index covers ' + TRegEx.Escape(Uncovered);

    var A: TInRun:= InvokeIn(Uncovered, False);
    FRec.Add('A: uncovered file -- exit 0', A.Exit = 0, 'exit=' + IntToStr(A.Exit));
    FRec.Add('A: uncovered file -- stdout empty', A.Out = '', 'stdout=''' + A.Out + '''');
    FRec.Add('A: uncovered file -- stderr NOTE names the file', Rx(A.Err, NotePat), 'stderr=''' + A.Err + '''');

    var B: TInRun:= InvokeIn(Uncovered, True);
    FRec.Add('B: uncovered --json -- stdout is []', B.Out = '[]', 'stdout=''' + B.Out + '''');
    FRec.Add('B: uncovered --json -- stderr NOTE names the file', Rx(B.Err, NotePat), 'stderr=''' + B.Err + '''');

    var C: TInRun:= InvokeIn(Covered, False);
    FRec.Add('C: covered file -- prints its DB', EndsApp(C.Out), 'stdout=''' + C.Out + '''');
    FRec.Add('C: covered file -- no NOTE', not Rx(C.Err, 'NOTE: no index covers'), 'stderr=''' + C.Err + '''');

    var D: TInRun:= InvokeIn(Covered, True);
    var DCount: Integer:= 0;
    var DFirst: string:= '';
    var DJ: TJSONValue:= TJSONObject.ParseJSONValue(D.Out);
    try
      if DJ is TJSONArray then
      begin
        DCount:= TJSONArray(DJ).Count;
        if DCount > 0 then
          DFirst:= TJSONArray(DJ).Items[0].Value;
      end;
    finally
      DJ.Free;
    end;
    FRec.Add('D: covered --json -- one DB', (DCount = 1) and EndsApp(DFirst), 'stdout=''' + D.Out + '''');
    FRec.Add('D: covered --json -- no NOTE', not Rx(D.Err, 'NOTE: no index covers'), 'stderr=''' + D.Err + '''');

    // E / F (X-10): the config itself names the root, but the index was never built.
    var E: TInRun:= InvokeIn(Covered, False);
    var NotBuilt: string:= 'NOTE: the config covers ' + TRegEx.Escape(Covered) + ' but its index is not built';
    FRec.Add('E: config root, index not built -- exit 0 and DB still printed', (E.Exit = 0) and EndsApp(E.Out), 'exit=' + IntToStr(E.Exit) + ' stdout=''' + E.Out + '''');
    FRec.Add('E: config root, index not built -- stderr NOTE names file and DB', Rx(E.Err, NotBuilt) and Rx(E.Err, 'App\.sqlite'), 'stderr=''' + E.Err + '''');
    Fx.Put('cov\_D-RAG\App.sqlite', 'x');
    var F2: TInRun:= InvokeIn(Covered, False);
    FRec.Add('F: index file exists -- no not-built NOTE', not Rx(F2.Err, 'is not built'), 'stderr=''' + F2.Err + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9ResolveDbsInUncoveredTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9ResolveDbsInUncoveredTest.T1ResolveDbsInUncoveredCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolveDbsInUncoveredCheck', ['A: uncovered file -- exit 0', 'A: uncovered file -- stdout empty', 'A: uncovered file -- stderr NOTE names the file',
    'B: uncovered --json -- stdout is []', 'B: uncovered --json -- stderr NOTE names the file', 'C: covered file -- prints its DB', 'C: covered file -- no NOTE',
    'D: covered --json -- one DB', 'D: covered --json -- no NOTE', 'E: config root, index not built -- exit 0 and DB still printed',
    'E: config root, index not built -- stderr NOTE names file and DB', 'F: index file exists -- no not-built NOTE']);
  TDUnitX.RegisterTestFixture(TDLT4fs9ResolveDbsInUncoveredTest);

end.
