unit DLT.T2o1.DocdriftSplit;

/// <summary>Twin of run_v161_docdrift_split.ps1 (1.61 DOCDRIFT): doc-drift means a HUMAN-written doc disagrees with the code; engine-written text that is merely behind the index (a stale managed facts block) is reported as doc-engine-refresh at info (S1-S5, M1/M2 marker migration), and a case-only file-name difference in the "Called from" list is not drift (C0-C2).</summary>
/// <remarks>Same checks and expectations as the runner (19 checks). The two units are the runner's here-strings, kept verbatim as tests\dltester\areas\t2o1\fixtures\docdrift_*.txt. `document --apply` runs as a spawned engine process (TDLProcess, DLTESTER_ENGINE_EXE: the in-process `document` caches across --db); index, lint, rules and the --fix run in-process (TDLEngine). Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_docdrift_split.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1DocdriftSplitTest = class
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
    procedure O1DocdriftSplitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit;

const
  FactsMsg = 'managed facts block';
  ReturnsMsg = 'documented <returns> but the routine returns no value';

type
  /// <summary>The scratch tree of one run: the two units, the DB and the helpers over them.</summary>
  TDrift = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Creates the tree over a scratch fixture.</summary>
    /// <param name="pFx">The scratch fixture; not owned.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Re-indexes the tree.</summary>
    procedure Reindex;
    /// <summary>Lints the target with the project rules.</summary>
    /// <returns>The findings.</returns>
    function LintRows: TArray<TTwinFind>;
    /// <summary>Writes the target text.</summary>
    /// <param name="pText">New text.</param>
    procedure SetText(const pText: string);
    /// <summary>Reads the target text.</summary>
    /// <returns>The text.</returns>
    function GetText: string;
    /// <summary>Runs `document --apply` as a spawned engine.</summary>
    procedure DocumentApply;
    /// <summary>Path of the target unit.</summary>
    /// <returns>The path.</returns>
    function PathOf: string;
  end;

constructor TDrift.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FFx.Put('src\uTarget.pas', TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2o1\fixtures\docdrift_1.txt'), TEncoding.ASCII));
  FFx.Put('src\uCaller.pas', TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2o1\fixtures\docdrift_2.txt'), TEncoding.ASCII));
end;

function TDrift.PathOf: string;
begin
  Result:= FFx.P('src\uTarget.pas');
end;

procedure TDrift.Reindex;
begin
  TDLEngine.Run(['index', FFx.P('src'), '--db', FFx.Db], FFx.Work);
end;

function TDrift.LintRows: TArray<TTwinFind>;
begin
  Result:= TTwinKit.FindsOf(TDLEngine.Run(['lint', PathOf, '--db', FFx.Db, '--project-rules', '--json'], FFx.Work).StdOut);
end;

procedure TDrift.SetText(const pText: string);
begin
  TFile.WriteAllText(PathOf, pText, TEncoding.ASCII);
end;

function TDrift.GetText: string;
begin
  Result:= TFile.ReadAllText(PathOf, TEncoding.ASCII);
end;

procedure TDrift.DocumentApply;
begin
  TDLProcess.Run(TDLPaths.EngineExe, ['document', '--unit', PathOf, '--db', FFx.Db, '--apply', '--no-backup'], FFx.Work);
end;

/// <summary>The findings of one rule whose message contains the text ('' = any).</summary>
function RowsOf(const pRows: TArray<TTwinFind>; const pRule, pLike: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var R: TTwinFind in pRows do
    if (R.Rule = pRule) and ((pLike = '') or R.Msg.Contains(pLike)) then
      Result:= Result + [R];
end;

/// <summary>The findings as detail text.</summary>
function Brief(const pRows: TArray<TTwinFind>): string;
begin
  Result:= '';
  for var R: TTwinFind in pRows do
    Result:= Result + (if Result = '' then '' else ' | ') + R.Rule + '@' + IntToStr(R.Line) + ':' + R.Msg;
end;

/// <summary>How many findings of the rule sit on the line.</summary>
function OnLine(const pRows: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= Length(TTwinKit.At(pRows, pRule, pLine));
end;

procedure TDLT2o1DocdriftSplitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2odocdrift');
  var D: TDrift:= TDrift.Create(Fx);
  try
    D.Reindex;
    D.DocumentApply;
    D.Reindex;
    // The human error is added AFTER document --apply: the writer drops a <returns> on a procedure.
    var Txt: string:= D.GetText;
    var Mk: string:= '    /// <summary>Does nothing useful.</summary>';
    var At: Integer:= Txt.IndexOf(Mk);
    var Eol: Integer:= (if At < 0 then -1 else Txt.IndexOf(#10, At));
    if Eol >= 0 then
      Txt:= Txt.Substring(0, Eol + 1) + '    /// <returns>A value a procedure cannot return.</returns>'#13#10 + Txt.Substring(Eol + 1);
    D.SetText(Txt);
    D.Reindex;
    FRec.Add('SETUP: document --apply wrote a Called from entry for Work', C4Rx(Txt, 'Called from: uCaller\.Drive\d \(uCaller\.pas\)'), Txt);
    // Seven callers over a cap of five: the list is a WINDOW, which BlockDrifted byte-compares -- the path the case flip reached.
    FRec.Add('SETUP: the Called from list is a window (+N more)', C4Rx(Txt, 'Called from: [^<]*\(\+\d+ more\)'), Txt);
    FRec.Add('SETUP: the human <returns> on Plain is in place', C4Rx(Txt, '<returns>A value a procedure'), Txt);

    // --- C0 sanity: freshly documented, nothing stale
    var R: TArray<TTwinFind>:= D.LintRows;
    FRec.Add('C0 fresh block: no doc-engine-refresh', Length(RowsOf(R, 'doc-engine-refresh', '')) = 0, Brief(R));
    FRec.Add('C0 fresh block: no facts-block doc-drift', Length(RowsOf(R, 'doc-drift', FactsMsg)) = 0, Brief(R));

    // --- S2: human-written <returns> on a procedure stays doc-drift
    FRec.Add('S2 <returns> on a procedure is doc-drift', Length(RowsOf(R, 'doc-drift', ReturnsMsg)) >= 1, Brief(R));
    FRec.Add('S2 <returns> on a procedure is NOT doc-engine-refresh', Length(RowsOf(R, 'doc-engine-refresh', ReturnsMsg)) = 0, Brief(R));

    // --- C1: case-only file-name flip is not drift
    D.SetText(Txt.Replace('(uCaller.pas)', '(UCALLER.PAS)'));
    D.Reindex;
    R:= D.LintRows;
    FRec.Add('C1 file-name case flip: no doc-engine-refresh', Length(RowsOf(R, 'doc-engine-refresh', '')) = 0, Brief(R));
    FRec.Add('C1 file-name case flip: no facts-block doc-drift', Length(RowsOf(R, 'doc-drift', FactsMsg)) = 0, Brief(R));

    // --- C2 / S1: a real content change in the entry IS stale
    D.SetText(Txt.Replace('uCaller.Drive1 (uCaller.pas)', 'uCaller.Gone (uCaller.pas)'));
    D.Reindex;
    R:= D.LintRows;
    var Er: TArray<TTwinFind>:= RowsOf(R, 'doc-engine-refresh', '');
    FRec.Add('C2/S1 stale facts block is doc-engine-refresh', Length(Er) >= 1, Brief(R));
    FRec.Add('S1 doc-engine-refresh severity is info', (Length(Er) >= 1) and (Er[0].Severity = 'info'), Brief(Er));
    FRec.Add('S1 stale facts block is NOT doc-drift (facts message)', Length(RowsOf(R, 'doc-drift', FactsMsg)) = 0, Brief(R));

    // --- M1 / M2 (v163 REV-MISC): the split's MIGRATION is visible; an old doc-drift marker does not cover it, a re-marked one does
    var Stale: string:= D.GetText;
    var ErLine: Integer:= (if Length(Er) >= 1 then Er[0].Line else 1);   // no finding: the checks below fail by themselves
    var Lines: TArray<string>:= Stale.Split([#13#10]);
    Lines[ErLine - 1]:= Lines[ErLine - 1] + '  // dl:ok doc-drift -- REVIEWED 2026-12-01 v163 REV-MISC: migration control';
    D.SetText(string.Join(#13#10, Lines));
    D.Reindex;
    R:= D.LintRows;
    FRec.Add('M1 an old dl:ok doc-drift marker does NOT cover doc-engine-refresh (finding stays)', OnLine(R, 'doc-engine-refresh', ErLine) >= 1, 'line ' + IntToStr(ErLine) + ' :: ' + Brief(R));
    // M2 is M1's positive control: the same line, the same marker shape, only the rule id differs.
    Lines:= Stale.Split([#13#10]);
    Lines[ErLine - 1]:= Lines[ErLine - 1] + '  // dl:ok doc-engine-refresh -- REVIEWED 2026-12-01 v163 REV-MISC: migration control';
    D.SetText(string.Join(#13#10, Lines));
    D.Reindex;
    R:= D.LintRows;
    FRec.Add('M2 re-marked dl:ok doc-engine-refresh covers it (no finding on the line)', OnLine(R, 'doc-engine-refresh', ErLine) = 0, 'line ' + IntToStr(ErLine) + ' :: ' + Brief(R));
    D.SetText(Stale);
    D.Reindex;

    // --- S3: the catalogue
    var Rj: string:= TDLEngine.Run(['rules', '--json', '--rule', 'doc-engine-refresh'], Fx.Work).StdOut;
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Rj);
    var Cat: TJSONObject:= nil;
    try
      var Arr: TJSONValue:= (if Doc = nil then nil else Doc.FindValue('rules'));
      if Arr is TJSONArray then
        for var V: TJSONValue in TJSONArray(Arr) do
          if (V is TJSONObject) and (C4Str(V, 'id') = 'doc-engine-refresh') and (Cat = nil) then
            Cat:= TJSONObject(V);
      FRec.Add('S3 rules --json lists doc-engine-refresh', Cat <> nil, Rj);
      FRec.Add('S3 category documentation, default severity info, ON, fixable', (Cat <> nil) and (C4Str(Cat, 'category') = 'documentation') and (C4Str(Cat, 'default_severity') = 'info') and
        C4IsTrue(Cat, 'default_enabled') and C4IsTrue(Cat, 'fixable'), Rj);
    finally
      Doc.Free;
    end;

    // --- S4 / S5: the fix clears it
    var Fo: TDLRunResult:= TDLEngine.Run(['lint', D.PathOf, '--db', Fx.Db, '--project-rules', '--fix', '--fix-rule', 'doc-engine-refresh', '--apply', '--no-compile-gate', '--no-backup'], Fx.Work);
    var After: string:= D.GetText;
    FRec.Add('S4 --fix-rule doc-engine-refresh rewrote the block', not After.Contains('uCaller.Gone') and After.Contains('uCaller.Drive1 '), Fo.Both);
    D.Reindex;
    R:= D.LintRows;
    FRec.Add('S5 after the fix: no doc-engine-refresh', Length(RowsOf(R, 'doc-engine-refresh', '')) = 0, Brief(R));
    FRec.Add('S5 after the fix: the human doc-drift on Plain is untouched', Length(RowsOf(R, 'doc-drift', ReturnsMsg)) >= 1, Brief(R));
  finally
    D.Free;
    Fx.Free;
  end;
end;

procedure TDLT2o1DocdriftSplitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1DocdriftSplitTest.O1DocdriftSplitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1DocdriftSplitCheck', ['SETUP: document --apply wrote a Called from entry for Work', 'SETUP: the Called from list is a window (+N more)', 'SETUP: the human <returns> on Plain is in place',
    'C0 fresh block: no doc-engine-refresh', 'C0 fresh block: no facts-block doc-drift', 'S2 <returns> on a procedure is doc-drift', 'S2 <returns> on a procedure is NOT doc-engine-refresh',
    'C1 file-name case flip: no doc-engine-refresh', 'C1 file-name case flip: no facts-block doc-drift', 'C2/S1 stale facts block is doc-engine-refresh', 'S1 doc-engine-refresh severity is info',
    'S1 stale facts block is NOT doc-drift (facts message)', 'M1 an old dl:ok doc-drift marker does NOT cover doc-engine-refresh (finding stays)',
    'M2 re-marked dl:ok doc-engine-refresh covers it (no finding on the line)', 'S3 rules --json lists doc-engine-refresh', 'S3 category documentation, default severity info, ON, fixable',
    'S4 --fix-rule doc-engine-refresh rewrote the block', 'S5 after the fix: no doc-engine-refresh', 'S5 after the fix: the human doc-drift on Plain is untouched']);
  TDUnitX.RegisterTestFixture(TDLT2o1DocdriftSplitTest);

end.
