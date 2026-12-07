unit DLT.T5as5.ReturnsOwnerOrder;

/// <summary>Twin of tests\autodoc\run_doc_returns_owner_order.ps1: a record-returning function gets no "Owns returned" line
/// whatever the unit order of the index, a class return keeps "Owns returned: borrowed", and after an incremental reindex the
/// doc-engine-refresh rule is silent and `document` proposes no edit.</summary>
/// <remarks>8 checks -> 8 tests. Every engine call is a spawned lane engine (lint findings and index state are fresh-process
/// state). Not blocked: the scan's "LSP" / "Serve" are comment words. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_doc_returns_owner_order.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5ReturnsOwnerOrderTest = class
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
    procedure OwnerOrderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5as5.Common;

/// <summary>Number of items of the JSON array that starts at the first [ of a text (the runner's $arr.Count).</summary>
function ArrCount(const pRaw: string): Integer;
begin
  Result:= 0;
  var I: Integer:= pRaw.IndexOf('[');
  if I < 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pRaw.Substring(I));
  try
    if V is TJSONArray then
      Result:= TJSONArray(V).Count;
  finally
    V.Free;
  end;
end;

procedure TDLT5as5ReturnsOwnerOrderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Scratch: string:= TDLWorkDir.New('t5as5roorder');
  try
    var Cwd: string:= TPath.Combine(Scratch, 'cwd');
    var Src: string:= TPath.Combine(Scratch, 'src');
    TDirectory.CreateDirectory(Cwd);
    TDirectory.CreateDirectory(Src);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autodoc\fixtures\returns_owner_order'), '*.pas') do
      TFile.Copy(F, TPath.Combine(Src, TPath.GetFileName(F)), True);
    var Db: string:= TPath.Combine(Src, 'q.sqlite');
    var Owner: string:= TPath.Combine(Src, 'A_Owner.pas');
    FRec.Add('fresh index exits 0', T5S5.Eng(['index', Src, '--db', Db], Cwd).ExitCode = 0);
    FRec.Add('document --apply exits 0', T5S5.Eng(['document', '--unit', Owner, '--db', Db, '--apply', '--no-backup'], Cwd).ExitCode = 0);
    var ValBlock: string:= T5S5.BlockAbove(Owner, '^\s*function\s+Value\s*:');
    var ThingBlock: string:= T5S5.BlockAbove(Owner, '^\s*function\s+Thing\s*:');
    FRec.Add('Value has a doc block at all (the apply ran)', ValBlock <> '');
    FRec.Add('Value (record return) carries NO Owns returned line', not TRegEx.IsMatch(ValBlock, 'Owns returned', [roIgnoreCase]), ValBlock);
    FRec.Add('POSITIVE CONTROL: Thing (class return) carries Owns returned: borrowed', TRegEx.IsMatch(ThingBlock, 'Owns returned: borrowed', [roIgnoreCase]), ThingBlock);
    TFile.AppendAllText(Owner, #13#10, TEncoding.ASCII);
    FRec.Add('incremental reindex exits 0', T5S5.Eng(['index', Src, '--db', Db], Cwd).ExitCode = 0);
    var N: Integer:= ArrCount(T5S5.Eng(['lint', Owner, '--db', Db, '--rule', 'doc-engine-refresh', '--project-rules', '--json'], Cwd).StdOut);
    FRec.Add('doc-drift after incremental reindex is 0', N = 0, 'got ' + IntToStr(N));
    var Dry: string:= T5S5.Eng(['document', '--unit', Owner, '--db', Db], Cwd).Both;
    FRec.Add('document after incremental reindex proposes no edit', not TRegEx.IsMatch(Dry, '(?m)^\s*(insert|delete)\b', [roIgnoreCase]), Dry);
  finally
    TDLWorkDir.Drop(Scratch);
  end;
end;

procedure TDLT5as5ReturnsOwnerOrderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5ReturnsOwnerOrderTest.OwnerOrderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('OwnerOrderCheck', [
    'fresh index exits 0', 'document --apply exits 0', 'Value has a doc block at all (the apply ran)',
    'Value (record return) carries NO Owns returned line', 'POSITIVE CONTROL: Thing (class return) carries Owns returned: borrowed',
    'incremental reindex exits 0', 'doc-drift after incremental reindex is 0', 'document after incremental reindex proposes no edit']);
  TDUnitX.RegisterTestFixture(TDLT5as5ReturnsOwnerOrderTest);

end.
