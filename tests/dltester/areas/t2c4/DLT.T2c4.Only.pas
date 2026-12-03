unit DLT.T2c4.Only;

/// <summary>`convert-apply --only` reports which names matched and which did not (only_matched / only_unmatched, the text
/// "ignored" line), and an `--only` run skips a `#unuse` that would leave an unconverted instance (uses[] skipped row +
/// warning), with the info capability only_skips_unit_rules.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_only.ps1 (12 checks -> 12 tests, same expectations; fixture folder
/// tests\autotest\fixtures\unitrules copied to a scratch folder). The runs happen once, in order, in the fixture set-up
/// (the N4b `--apply` run mutates the unit last). Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_only.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4OnlyTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Copies and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure OnlyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T2a1;

/// <summary>PowerShell Arr: the elements of a JSON array joined with a comma.</summary>
function Arr(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= string.Join(',', C4Strs(pJ, pPath));
end;

procedure TDLT2c4OnlyTest.SetupFixture;  // dl:ok cyclomatic-complexity@912b -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4only');
  try
    Fx.CopyFixture('tests\autotest\fixtures\unitrules');
    Fx.Index;
    FRec.Add('V', TFile.Exists(Fx.Db));
    var F: string:= Fx.P('R26Form.pas');
    // ---- N3
    var R: TC4Res:= Fx.Apply(F, Fx.P('r26convert.rules'), ['--only', 'btnOne', '--format', 'json']);
    FRec.Add('N3a', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 1) and (Arr(R.J, 'only_matched') = 'btnOne') and  // dl:ok boolean-expression-complexity@e723 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (R.J.FindValue('only_unmatched') <> nil) and (C4Len(R.J, 'only_unmatched') = 0), R.Out);
    R:= Fx.Apply(F, Fx.P('r26convert.rules'), ['--only', 'btnOne,Nope', '--format', 'json']);
    FRec.Add('N3b', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true') and (C4Len(R.J, 'converted') = 1) and  // dl:ok boolean-expression-complexity@1a25 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (Arr(R.J, 'only_matched') = 'btnOne') and (Arr(R.J, 'only_unmatched') = 'Nope'), R.Out);
    R:= Fx.Apply(F, Fx.P('r26convert.rules'), ['--only', 'BTNONE', '--format', 'json']);
    var Conv: TArray<string>:= C4Strs(R.J, 'converted');
    FRec.Add('N3c', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 1) and C4Rx(Conv[0], 'btnOne') and (Arr(R.J, 'only_matched') = 'BTNONE'), R.Out);
    R:= Fx.Apply(F, Fx.P('r26convert.rules'), ['--format', 'json']);
    FRec.Add('N3d', (R.Code = 0) and (R.J <> nil) and (R.J.FindValue('only_matched') <> nil) and (C4Len(R.J, 'only_matched') = 0) and  // dl:ok boolean-expression-complexity@4ffc -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (C4Len(R.J, 'only_unmatched') = 0) and (C4Len(R.J, 'converted') = 2), R.Out);
    R:= Fx.Apply(F, Fx.P('r26convert.rules'), ['--only', 'btnOne,Nope,Zip']);
    FRec.Add('N3e', (R.Code = 0) and C4Rx(R.Out, '(?m)^--only: no #convert instance named Nope, Zip \(ignored\)\r?$'), R.Out);
    R:= Fx.Apply(F, Fx.P('r26convert.rules'), ['--only', 'Nope', '--format', 'json']);
    FRec.Add('N3f', (R.J <> nil) and (C4Len(R.J, 'only_matched') = 0) and (Arr(R.J, 'only_unmatched') = 'Nope'), R.Out);
    // ---- N4
    R:= Fx.Run(['info', '--json']);
    FRec.Add('N4a', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.only_skips_unit_rules'), R.Out);
    // control FIRST (dry run, file untouched): without --only both convert and the #unuse LibA removal is planned
    R:= Fx.Apply(F, Fx.P('r26unuse.rules'), ['--format', 'json']);
    var Removed, Skipped: Integer;
    Removed:= 0;
    Skipped:= 0;
    for var U: TJSONObject in C4Objs(R.J, 'uses') do
    begin
      if SameText(C4Str(U, 'action'), 'remove') and SameText(C4Str(U, 'unit'), 'LibA') then
        Inc(Removed);
      if SameText(C4Str(U, 'action'), 'skipped') then
        Inc(Skipped);
    end;
    FRec.Add('N4e', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 2) and (TT2a1.PathStr(R.J, 'uses_removed') = '1') and  // dl:ok boolean-expression-complexity@3fd0 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (Removed = 1) and (Skipped = 0), R.Out);
    R:= Fx.Apply(F, Fx.P('r26unuse.rules'), ['--only', 'btnOne', '--apply', '--no-backup', '--format', 'json']);
    var T: string:= Fx.Text('R26Form.pas');
    FRec.Add('N4b', (R.Code = 0) and C4Rx(T, 'btnOne: TDstBtn;') and C4Rx(T, 'btnTwo: TSrcBtn;') and C4Rx(T, '\bLibA\b') and C4Rx(T, '\bLibB\b'), R.Out + #10 + T);
    var Sk: Integer:= 0;
    for var U: TJSONObject in C4Objs(R.J, 'uses') do
      if SameText(C4Str(U, 'action'), 'skipped') and SameText(C4Str(U, 'unit'), 'LibA') and SameText(C4Str(U, 'rule'), '#unuse LibA') and
        SameText(C4Str(U, 'reason'), 'would leave 1 unconverted instance(s) of TSrcBtn') then
        Inc(Sk);
    FRec.Add('N4c', (R.J <> nil) and (Sk = 1), R.Out);
    var Wn: Integer:= 0;
    for var S: string in C4Strs(R.J, 'warnings') do
      if C4Rx(S, '^line 3: warning: #unuse LibA skipped') then
        Inc(Wn);
    FRec.Add('N4d', (R.J <> nil) and (Wn = 1), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4OnlyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4OnlyTest.OnlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('OnlyCheck', ['V', 'N3a', 'N3b', 'N3c', 'N3d', 'N3e', 'N3f', 'N4a', 'N4e', 'N4b', 'N4c', 'N4d']);
  TDUnitX.RegisterTestFixture(TDLT2c4OnlyTest);

end.
