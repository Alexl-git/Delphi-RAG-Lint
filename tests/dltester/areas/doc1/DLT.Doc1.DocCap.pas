unit DLT.Doc1.DocCap;

/// <summary>document Called-from display cap (5 shown, "(+11 more)") and JSON action (run_doc_cap.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_cap.ps1 (7 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document Called-from display cap (5 shown, "(+11 more)") and JSON action (run_doc_cap.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DocCapTest = class
  strict private
    FWork: string;
    FLine: string;
    FAction: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>preview: a Called from: line is present.</summary>
    [Test] procedure PreviewHasCalledFrom;
    /// <summary>cap: line ends with "(+11 more)".</summary>
    [Test] procedure CapSuffix;
    /// <summary>cap: exactly 5 named callers shown.</summary>
    [Test] procedure FiveNamedShown;
    /// <summary>cap: Caller01 shown (first).</summary>
    [Test] procedure Caller01Shown;
    /// <summary>cap: Caller05 shown (last kept).</summary>
    [Test] procedure Caller05Shown;
    /// <summary>cap: Caller06 NOT shown (past cap).</summary>
    [Test] procedure Caller06NotShown;
    /// <summary>json: action = created.</summary>
    [Test] procedure JsonActionCreated;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.JSON,
  System.RegularExpressions;

procedure TDLDoc1DocCapTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('doccap', ['tests\autodoc\fixtures\cap\cap_target.pas', 'tests\autodoc\fixtures\cap\cap_callers.pas'], Src);
  var Db: string:= FWork + '\cap.sqlite';
  TFX.Index(Src, Db, FWork);
  var Out: string:= TD1.Spawn(['document', '--qname', 'cap_target.Target', '--db', Db], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
  FLine:= TD1.FirstLine(Out, 'Called from:');
  var J: string:= TD1.Spawn(['document', '--qname', 'cap_target.Target', '--db', Db, '--json'], FWork).StdOut;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(J.Trim);
  try
    if V is TJSONObject then
      FAction:= TJSONObject(V).GetValue<string>('action', '');
  finally
    V.Free;
  end;
end;

procedure TDLDoc1DocCapTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DocCapTest.PreviewHasCalledFrom;
begin
  Assert.AreNotEqual('', FLine, 'Called from line');
end;

procedure TDLDoc1DocCapTest.CapSuffix;
begin
  Assert.IsTrue(TD1.M(FLine, '\(\+11 more\)\s*$'), FLine);
end;

procedure TDLDoc1DocCapTest.FiveNamedShown;
begin
  Assert.AreEqual(5, TRegEx.Matches(FLine, 'cap_callers\.Caller\d{2}', [roIgnoreCase]).Count, FLine);  // dl:ok magic-literal@498a -- REVIEWED 2026-12-03 DTEST1b: the display cap of the old runner check
end;

procedure TDLDoc1DocCapTest.Caller01Shown;
begin
  Assert.IsTrue(TD1.M(FLine, 'cap_callers\.Caller01\b'), FLine);
end;

procedure TDLDoc1DocCapTest.Caller05Shown;
begin
  Assert.IsTrue(TD1.M(FLine, 'cap_callers\.Caller05\b'), FLine);
end;

procedure TDLDoc1DocCapTest.Caller06NotShown;
begin
  Assert.IsFalse(TD1.M(FLine, 'cap_callers\.Caller06\b'), FLine);
end;

procedure TDLDoc1DocCapTest.JsonActionCreated;
begin
  Assert.AreEqual('created', FAction, 'json action');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DocCapTest);

end.
