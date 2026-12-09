unit DLT.T4fs15.PurityEmit;

/// <summary>Twin of run_purity_emit.ps1 (purity v2 Task 5): the consumer side of the stored verdict. The `Effect-free (proven)` fact line is READ from
/// symbol_facts.effect_free (proven routine carries it once, `Pure` is never emitted, a global write and its caller carry nothing), the hover JSON exposes
/// effect_free / effect_summary / effect_witness, the managed doc block carries the line in its fixed slot, and a NULL verdict (cleared behind the engine's
/// back) prints nothing and reads -1 in JSON.</summary>
/// <remarks>Twin of run_purity_emit.ps1. Thirteen checks with the runner's own conditions (compares case-insensitive as PowerShell -eq / -match; a JSON null
/// is not an empty string). The runner's DlSqlite.ExecChanges UPDATE is done with the engine's sqlite3.dll on the SCRATCH DB (TS8Sql.Exec), the changed-row
/// count being the symbol_facts row count read just before it. The fixture unit is written ASCII CRLF into a scratch folder and documented in place there.
/// Not thread-safe. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_emit.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15PurityEmitTest = class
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
    procedure T1S15PurityEmitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  ID_00 = '0. index exits 0';
  ID_26A = '26a. proven routine hover carries "Effect-free (proven)" exactly once';
  ID_26B = '26b. "Pure" is never emitted on any of the three';
  ID_26C = '26c. CONTROL a global write is NOT proven, so it has NO effect line';
  ID_26D = '26d. CONTROL its CALLER is not proven either (the verdict is interprocedural)';
  ID_12A = '12a. hover JSON exposes effect_free / effect_summary / effect_witness';
  ID_12B = '12b. proven: effect_free 1, empty summary, empty witness';
  ID_29A = '29a. the managed block carries the new line in the fixed slot (last Phase 3 line)';
  ID_29B = '29b. no <para>Pure</para> survives anywhere in the regenerated file';
  ID_29C = '29c. CONTROL all three routines got a managed block';
  ID_27A = '27a. the verdict was cleared on every facts row';
  ID_27B = '27b. a NULL verdict prints no effect line (and no Pure)';
  ID_27C = '27c. JSON effect_free is -1 ("not computed"), never 0 ("not proven")';
  UnitText = 'unit uEmit;'#13#10#13#10'interface'#13#10#13#10'function AddUp(A, B: Integer): Integer;'#13#10'procedure WriteGlobal;'#13#10'procedure Driver;'#13#10#13#10 +
    'implementation'#13#10#13#10'var'#13#10'  G: Integer;'#13#10#13#10'function AddUp(A, B: Integer): Integer;'#13#10'begin'#13#10'  Result := A + B;'#13#10'end;'#13#10#13#10 +
    'procedure WriteGlobal;'#13#10'begin'#13#10'  G := G + 1;'#13#10'end;'#13#10#13#10'procedure Driver;'#13#10'begin'#13#10'  WriteGlobal;'#13#10'  AddUp(1, 2);'#13#10'end;'#13#10#13#10 +
    'end.'#13#10;
  EFFECT_PROVEN = 'Effect-free (proven)';

/// The parsed hover JSON of the runner's Get-HoverJson (a JSON object; nil for blank output). Throws on invalid JSON, as ConvertFrom-Json under Stop.
function HoverJson(pFx: TC4Fx; const pDb, pQName: string): TJSONValue;
begin
  var Raw: string:= TT3.Go(pFx, ['hover', '--qname', pQName, '--db', pDb, '--format', 'json']).StdOut;
  Result:= nil;
  if Raw.Trim = '' then Exit;
  Result:= TJSONObject.ParseJSONValue(Raw);
  if Result = nil then raise EJSONException.Create('hover JSON did not parse: ' + Raw);
end;

/// The runner's Get-HoverFacts: the .facts strings of the hover JSON.
function HoverFacts(pFx: TC4Fx; const pDb, pQName: string): TArray<string>;
begin
  Result:= nil;
  var J: TJSONValue:= HoverJson(pFx, pDb, pQName);
  try
    if J is TJSONObject then
    begin
      var F: TJSONValue:= TJSONObject(J).GetValue('facts');
      if F is TJSONArray then
        for var E: TJSONValue in TJSONArray(F) do
          Result:= Result + [E.Value];
    end;
  finally
    J.Free;
  end;
end;

function CountExact(const pFacts: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var F: string in pFacts do
    if SameText(F.Trim, pText) then Inc(Result);
end;

function AnyMatch(const pFacts: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var F: string in pFacts do
    if TRegEx.IsMatch(F, pPattern, [roIgnoreCase]) then Inc(Result);
end;

function Join(const pFacts: TArray<string>): string;
begin
  Result:= string.Join(' | ', pFacts);
end;

/// A non-null JSON member as text ('' + False for an absent member or a JSON null: PowerShell $null).
function Member(pJ: TJSONValue; const pKey: string; out pText: string): Boolean;
begin
  pText:= '';
  Result:= False;
  if pJ is not TJSONObject then Exit;
  var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
  if (V = nil) or (V is TJSONNull) then Exit;
  pText:= V.Value;
  Result:= True;
end;

function NumIs(pJ: TJSONValue; const pKey, pText: string): Boolean;
begin
  var T: string;
  Result:= Member(pJ, pKey, T) and (T = pText);
end;

function StrIs(pJ: TJSONValue; const pKey, pText: string): Boolean;
begin
  var T: string;
  Result:= Member(pJ, pKey, T) and SameText(T, pText);
end;

procedure TDLT4fs15PurityEmitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-purity');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var UnitPath: string:= TPath.Combine(Src, 'uEmit.pas');
    TFile.WriteAllText(UnitPath, UnitText, TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(Fx.P('e.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add(ID_00, Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));

    var Fa: TArray<string>:= HoverFacts(Fx, Db, 'uEmit.AddUp');
    var Fw: TArray<string>:= HoverFacts(Fx, Db, 'uEmit.WriteGlobal');
    var Fd: TArray<string>:= HoverFacts(Fx, Db, 'uEmit.Driver');
    FRec.Add(ID_26A, CountExact(Fa, EFFECT_PROVEN) = 1, 'AddUp facts: ' + Join(Fa));
    var All: TArray<string>:= Fa + Fw + Fd;
    FRec.Add(ID_26B, CountExact(All, 'Pure') = 0, Join(All));
    FRec.Add(ID_26C, AnyMatch(Fw, 'Effect-free') = 0, 'WriteGlobal facts: ' + Join(Fw));
    FRec.Add(ID_26D, AnyMatch(Fd, 'Effect-free') = 0, 'Driver facts: ' + Join(Fd));

    var Jw: TJSONValue:= HoverJson(Fx, Db, 'uEmit.WriteGlobal');
    try
      var Wit: string;
      FRec.Add(ID_12A, (Jw <> nil) and NumIs(Jw, 'effect_free', '0') and StrIs(Jw, 'effect_summary', 'g') and Member(Jw, 'effect_witness', Wit) and
        TRegEx.IsMatch(Wit, 'writes', [roIgnoreCase]), 'effect_witness=[' + Wit + ']');
    finally
      Jw.Free;
    end;
    var Ja: TJSONValue:= HoverJson(Fx, Db, 'uEmit.AddUp');
    try
      FRec.Add(ID_12B, (Ja <> nil) and NumIs(Ja, 'effect_free', '1') and StrIs(Ja, 'effect_summary', '') and StrIs(Ja, 'effect_witness', ''));
    finally
      Ja.Free;
    end;

    Fx.Cwd:= Src;
    TT3.Go(Fx, ['document', '--unit', UnitPath, '--db', Db, '--apply', '--no-backup']);
    Fx.Cwd:= '';
    var Text: string:= TFile.ReadAllText(UnitPath);
    FRec.Add(ID_29A, TRegEx.IsMatch(Text, '///\s*<para>Effect-free \(proven\)</para>\r?\n\s*///\s*<!-- drag-lint:auto END -->', [roIgnoreCase]));
    FRec.Add(ID_29B, not TRegEx.IsMatch(Text, '<para>Pure</para>', [roIgnoreCase]));
    var Begins: Integer:= C4Occ(Text, 'drag-lint:auto BEGIN');
    FRec.Add(ID_29C, Begins = 3, 'begins=' + IntToStr(Begins));  // dl:ok magic-literal@56fd -- REVIEWED 2026-12-09 DTEST4F: the runner's own expected block count (three routines)

    var Total: string:= TS8Sql.Scalar(Db, 'SELECT count(*) FROM symbol_facts');
    var Upd: Integer:= TS8Sql.Exec(Db, 'UPDATE symbol_facts SET effect_free=NULL, effect_summary=NULL, effect_witness=NULL');
    Assert.AreEqual(0, Upd, 'FATAL: the UPDATE of the scratch DB failed');
    FRec.Add(ID_27A, TRegEx.IsMatch(Total, '^[1-9]\d*$'), 'rows=[' + Total + ']');
    var Fn: TArray<string>:= HoverFacts(Fx, Db, 'uEmit.AddUp');
    var Bad: Integer:= 0;
    for var F: string in Fn do
      if TRegEx.IsMatch(F, 'Effect-free', [roIgnoreCase]) or SameText(F.Trim, 'Pure') then Inc(Bad);
    FRec.Add(ID_27B, Bad = 0, Join(Fn));
    var Jn: TJSONValue:= HoverJson(Fx, Db, 'uEmit.AddUp');
    try
      FRec.Add(ID_27C, (Jn <> nil) and NumIs(Jn, 'effect_free', '-1'));
    finally
      Jn.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15PurityEmitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15PurityEmitTest.T1S15PurityEmitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15PurityEmitCheck', [ID_00, ID_26A, ID_26B, ID_26C, ID_26D, ID_12A, ID_12B, ID_29A, ID_29B, ID_29C, ID_27A, ID_27B, ID_27C]);
  TDUnitX.RegisterTestFixture(TDLT4fs15PurityEmitTest);

end.
