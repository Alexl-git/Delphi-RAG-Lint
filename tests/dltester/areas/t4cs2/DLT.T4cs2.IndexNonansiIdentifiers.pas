unit DLT.T4cs2.IndexNonansiIdentifiers;

/// <summary>Twin of run_index_nonansi_identifiers.ps1 (INBOX conv-enc-nonansi-identifiers-lossy item 1): a Delphi identifier with non-ANSI letters (Cyrillic) used to be stored as '?' per letter, so `query --name` could not find it by its real spelling. The fixture is generated from code points (this unit stays 7-bit ASCII), written as UTF-8 WITHOUT a BOM and WITH a BOM; both must land in symbols.name / qualified_name as the same UTF-8 bytes, be found by `query --name` (exact, same id) and leave no literal '?' in any stored name. CONTROL: the ASCII class in the same files passes on the pre-fix engine too.</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1. The runner builds a check name from the hex of the expected bytes; the twin keeps the fixture's symbolic name instead (ids differ from the runner's text only there). Every engine call is a SPAWNED engine (non-ASCII arguments go through the Unicode command line); the hex of the UTF-8 bytes is computed in the twin. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_nonansi_identifiers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexNonansiIdentifiersTest = class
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
    procedure T1NonansiIdentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_INDEX = 'index exits 0';
  ID_NOQ = 'no stored symbol name holds a literal ?';
  NOBOM_CLS = 'TDst';
  BOM_CLS = 'TBom';

function IdStored(const pTag: string): string;
begin
  Result:= 'qualified_name stored as UTF-8: ' + pTag;
end;

function IdNameOf(const pTag: string): string;
begin
  Result:= 'name of that row is UTF-8: ' + pTag;
end;

function IdFound(const pTag: string): string;
begin
  Result:= 'query --name finds ' + pTag + ' by its real spelling (exact)';
end;

/// <summary>The runner's $cy: three Cyrillic letters built from code points.</summary>
function Cy: string;
begin
  Result:= string(Char($0434)) + Char($0430) + Char($043D);  // dl:ok magic-literal@5102 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
end;

/// <summary>The runner's Utf8Hex: the UTF-8 bytes of a text as upper-case hex.</summary>
function Utf8Hex(const pText: string): string;
begin
  Result:= '';
  for var B: Byte in TEncoding.UTF8.GetBytes(pText) do
    Result:= Result + IntToHex(B, 2);  // dl:ok concat-in-loop@f970 -- REVIEWED 2026-12-06 DTEST4C: a few characters per cell / line of a small fixture file
end;

/// <summary>The runner's UnitText: a class with a Cyrillic-suffixed method plus an ASCII control class.</summary>
function UnitText(const pUnit, pCls: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10 +
    '  ' + pCls + ' = class'#13#10'  public'#13#10'    procedure Run' + Cy + ';'#13#10'  end;'#13#10#13#10 +
    '  TPlainAscii' + pUnit + ' = class'#13#10'  public'#13#10'    procedure Go;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure ' + pCls + '.Run' + Cy + ';'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure TPlainAscii' + pUnit + '.Go;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

/// <summary>The runner's StoredAs: the row keyed by hex(qualified_name) exists and its name has the expected UTF-8 hex.</summary>
procedure StoredAs(pRec: TC4Rec; const pTag, pName, pQName: string; const pRows: TTwinRows);
begin
  var Idx: TArray<Integer>:= pRows.Idx(['hq', Utf8Hex(pQName)]);
  pRec.Add(IdStored(pTag), Length(Idx) >= 1, 'qnames=' + IntToStr(pRows.Count));
  if Length(Idx) >= 1 then
    pRec.Add(IdNameOf(pTag), SameText(pRows.Cell(Idx[0], 'hn'), Utf8Hex(pName)), 'actual=' + pRows.Cell(Idx[0], 'hn'));
end;

/// <summary>The runner's FoundBy: the id of the symbol with that name hex, then `query --name` must list it once as an exact match.</summary>
procedure FoundBy(pRec: TC4Rec; pFx: TC4Fx; const pDb, pTag, pName: string);  // dl:ok data-clump@7560 -- REVIEWED 2026-12-07 LINT168: test-helper signatures mirror the transcribed runner checks (record, query and name travel together by the 1:1 map to the runner); grouping them in a record would hide the map
begin
  var Ids: TTwinRows:= TT3.Sql(pFx, pDb, 'select id from symbols where hex(name) = ''' + Utf8Hex(pName) + '''');
  var Id: Int64:= (if Ids.Count >= 1 then StrToInt64(Ids.Cell(0, 'id')) else -1);
  var Txt: string:= TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']).StdOut;
  var Hits: Integer:= 0;
  var Total: Integer:= 0;
  var B: Integer:= Txt.IndexOf('[');
  var J: TJSONValue:= (if B >= 0 then TJSONObject.ParseJSONValue(Txt.Substring(B)) else nil);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
      begin
        Inc(Total);
        if (C4Int(E, 'id') = Id) and (C4Str(E, 'match_kind') = 'exact') then
          Inc(Hits);
      end;
  finally
    J.Free;
  end;
  pRec.Add(IdFound(pTag), (Id >= 0) and (Hits = 1), 'id=' + IntToStr(Id) + ' rows=' + IntToStr(Total));
end;

procedure TDLT4cs2IndexNonansiIdentifiersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2nonansiid');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var NoBomCls: string:= NOBOM_CLS + Cy;
    var BomCls: string:= BOM_CLS + Cy;
    TFile.WriteAllText(TPath.Combine(Src, 'uEncNoBom.pas'), UnitText('uEncNoBom', NoBomCls), TUTF8Encoding.Create(False));
    TFile.WriteAllText(TPath.Combine(Src, 'uEncBom.pas'), UnitText('uEncBom', BomCls), TUTF8Encoding.Create(True));
    var Db: string:= Fx.P('nonansi.sqlite');
    var Rc: Integer:= TT3.Go(Fx, ['index', Src, '--db', Db]).ExitCode;
    FRec.Add(ID_INDEX, Rc = 0, 'exit=' + IntToStr(Rc));
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'select name as n, hex(name) as hn, qualified_name as q, hex(qualified_name) as hq from symbols');
    // CONTROL (passes on the pre-fix engine).
    StoredAs(FRec, 'control TPlainAsciiuEncNoBom', 'TPlainAsciiuEncNoBom', 'uEncNoBom.TPlainAsciiuEncNoBom', Rows);
    FoundBy(FRec, Fx, Db, 'control TPlainAsciiuEncBom', 'TPlainAsciiuEncBom');
    // UTF-8 without BOM.
    StoredAs(FRec, 'no-BOM class', NoBomCls, 'uEncNoBom.' + NoBomCls, Rows);
    StoredAs(FRec, 'no-BOM method', 'Run' + Cy, 'uEncNoBom.' + NoBomCls + '.Run' + Cy, Rows);
    FoundBy(FRec, Fx, Db, 'no-BOM class', NoBomCls);
    // UTF-8 with BOM.
    StoredAs(FRec, 'BOM class', BomCls, 'uEncBom.' + BomCls, Rows);
    FoundBy(FRec, Fx, Db, 'BOM class', BomCls);
    var Qm: TTwinRows:= TT3.Sql(Fx, Db, 'select count(*) as c from symbols where instr(name, ''?'') > 0 or instr(qualified_name, ''?'') > 0');
    FRec.Add(ID_NOQ, (Qm.Count = 1) and (Qm.Cell(0, 'c') = '0'), 'count=' + (if Qm.Count > 0 then Qm.Cell(0, 'c') else '?'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexNonansiIdentifiersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexNonansiIdentifiersTest.T1NonansiIdentCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NonansiIdentCheck', [ID_INDEX, IdStored('control TPlainAsciiuEncNoBom'), IdNameOf('control TPlainAsciiuEncNoBom'),
    IdFound('control TPlainAsciiuEncBom'), IdStored('no-BOM class'), IdNameOf('no-BOM class'), IdStored('no-BOM method'), IdNameOf('no-BOM method'),
    IdFound('no-BOM class'), IdStored('BOM class'), IdNameOf('BOM class'), IdFound('BOM class'), ID_NOQ]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexNonansiIdentifiersTest);

end.
