unit DLT.T4ds2.GrammarExternalNoSemi;

/// <summary>Twin of run_grammar_external_no_semi.ps1 (E-SHLOBJ-PARSE, 1.46): a final `external L name '<string>'` without ';' parses before the next routine and before `end.` (Delphi 5 shlobj.pas shipped five such lines). Cases: shlobj (five D5 lines then end.), intfForm (interface), beforeAttr (no ';' then an [Attr] on the next declaration); regression control withSemi (the same declarations with ';', a string library, an index and a dependency). Asserted: zero parser-error / syntax-error findings over the set and every routine is a symbol; positive control: `external lib name` with no identifier and no ';' stays a finding, so the zero is a real zero.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (index with --library-db none --rule-cache-warm off, lint --rule, sql). Shares DLT.T4ds2.Common helpers with the dirword twin. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_external_no_semi.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2GrammarExternalNoSemiTest = class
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
    procedure T1ExternalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T4ds2.Common;

type
  /// <summary>One unit of the set: interface text, implementation text, expected routine names.</summary>
  TCase = record
    Name: string;
    Intf: string;
    Impl: string;
    Want: TArray<string>;
  end;

const
  ID_IDX_GOOD = 'index exits 0 (good)';
  ID_IDX_BAD = 'index exits 0 (bad)';
  ID_CONTROL = 'CONTROL `external lib name` without an identifier or ; raises a finding';
  ID_ZERO = 'ASSERT zero parser-error/syntax-error over the set';
  ID_ROWS = 'CONTROL symbols query returned rows';
  LIB_CONST = 'const'#10'  lib = ''lib.dll'';'#10;

function Cases: TArray<TCase>;
  function C(const pName, pIntf, pImpl: string; const pWant: array of string): TCase;
  begin
    Result.Name:= pName;
    Result.Intf:= pIntf;
    Result.Impl:= pImpl;
    Result.Want:= nil;
    for var W: string in pWant do
      Result.Want:= Result.Want + [W];
  end;
begin
  Result:= [
    C('shlobj', LIB_CONST + 'function A: Integer;'#10'function B: Integer;'#10'function C: Integer;'#10'procedure D;'#10'function E: Integer;'#10'function F: Integer;',
      'function A; external lib name ''A1'';'#10'function B; external lib name ''B1'''#10'function C; external lib name ''C1'''#10 +
      'function D2; external lib name ''C2'''#10'procedure D; external lib name ''D1'''#10'function E; external lib name ''E1'''#10,
      ['A', 'B', 'C', 'D2', 'D', 'E']),
    C('intfForm', 'function A: Integer; stdcall; external ''k32'' name ''GetA'''#10'procedure B; external ''k32'' name ''GetB'';', '', ['A', 'B']),
    C('beforeAttr', LIB_CONST + 'procedure A; external lib name ''A1'''#10'[Attr]'#10'procedure B;', '', ['A', 'B']),
    C('withSemi', LIB_CONST + 'function A: Integer; external lib name ''A1'';'#10'function B: Integer; stdcall; external ''k32'' name ''GetB'';'#10 +
      'procedure C; external lib index 5;'#10'procedure D; external lib;'#10'procedure E; cdecl; external lib name ''E1'' dependency ''c++abi'';', '',
      ['A', 'B', 'C', 'D', 'E'])];
end;

function IdAssert(const pC: TCase): string;
begin
  Result:= 'ASSERT ' + pC.Name + ': every routine is a symbol';
end;

procedure TDLT4ds2GrammarExternalNoSemiTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2extnosemi');
  try
    var All: TArray<TCase>:= Cases;
    for var K: TCase in All do
      TT4s2.PutUnit(Fx, 'good', K.Name, K.Intf, K.Impl, #10);
    // positive control: `name` with no identifier and no ';' is still a real syntax error
    TT4s2.PutUnit(Fx, 'bad', 'libOnly', LIB_CONST + 'function A: Integer; external lib name'#10'function B: Integer; external lib;', '', #10);
    var Good: string:= Fx.P('good');
    var Bad: string:= Fx.P('bad');
    var Gdb: string:= TPath.Combine(Good, 'g.sqlite');
    var Bdb: string:= TPath.Combine(Bad, 'b.sqlite');
    FRec.Add(ID_IDX_GOOD, TT4s2.BuildDb(Fx, Good, Gdb) = 0, '');
    FRec.Add(ID_IDX_BAD, TT4s2.BuildDb(Fx, Bad, Bdb) = 0, '');
    var BadHits: TArray<TTwinFind>:= TT4s2.ParseHits(Fx, Bad, Bdb);
    FRec.Add(ID_CONTROL, Length(BadHits) > 0, 'count=' + IntToStr(Length(BadHits)));
    var Hits: TArray<TTwinFind>:= TT4s2.ParseHits(Fx, Good, Gdb);
    var Where: string:= '';
    for var H: TTwinFind in Hits do
      Where:= Where + (if Where = '' then '' else ',') + ChangeFileExt(H.FileName, '') + ':L' + IntToStr(H.Line);
    FRec.Add(ID_ZERO, Length(Hits) = 0, 'count=' + IntToStr(Length(Hits)) + ' ' + Where);
    Fx.Cwd:= Good;
    var Rows: TTwinRows:= TT4s2.SymRows(Fx, Gdb);
    FRec.Add(ID_ROWS, Rows.Count > 0, 'rows=' + IntToStr(Rows.Count));
    for var K: TCase in All do
    begin
      var Mine: TArray<string>:= TT4s2.NamesOf(Rows, K.Name);
      var Missing: string:= '';
      for var W: string in K.Want do
        if not TT4s2.HasName(Mine, W) then
          Missing:= Missing + (if Missing = '' then '' else ',') + W;
      FRec.Add(IdAssert(K), Missing = '', 'missing=' + Missing);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2GrammarExternalNoSemiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2GrammarExternalNoSemiTest.T1ExternalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_IDX_GOOD, ID_IDX_BAD, ID_CONTROL, ID_ZERO, ID_ROWS];
  for var K: TCase in Cases do
    Ids:= Ids + [IdAssert(K)];
  TC4Registry.Add('T1ExternalCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4ds2GrammarExternalNoSemiTest);

end.
