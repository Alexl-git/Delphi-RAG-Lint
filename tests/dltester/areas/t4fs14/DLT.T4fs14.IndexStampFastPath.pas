unit DLT.T4fs14.IndexStampFastPath;

/// <summary>Twin of run_index_stamp_fast_path.ps1 (STAMP FAST PATH, 2026-10-14): an unchanged file is taken as up to date from its write time and size without reading it, a changed file is still re-parsed, and a files row without a recorded size (an older database) still counts as up to date through the full test, which then records the size.</summary>
/// <remarks>Twin of run_index_stamp_fast_path.ps1. 6 checks, label for label. The runner's DlSqlite reads are `sql --json` calls on the scratch DB; its one write (size = NULL) is TT4.Exec (the engine's own sqlite3.dll). "Parsed" counts the per-file progress lines (" -> N symbols") of an index run, as the runner does. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_stamp_fast_path.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14IndexStampFastPathTest = class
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
    procedure T1IndexStampFastPathCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4ds1.Common,
  DLT.T4fs14.Common;

{ One scratch unit (Write-Unit of the runner). }
procedure WriteUnit(pFx: TC4Fx; const pName: string; const pExtra: string = '');
begin
  pFx.Put('src\' + pName + '.pas', 'unit ' + pName + ';'#10#10'interface'#10#10'procedure Run' + pName + ';'#10 + pExtra + #10'implementation'#10#10 +
    'procedure Run' + pName + ';'#10'begin'#10'end;'#10#10'end.'#10);
end;

{ The rows of a sql --json answer as a JSON array of arrays (nil when it does not parse). Caller frees via pOwner. }
function RowsOf(const pJson: string; out pOwner: TJSONValue): TJSONArray;
begin
  Result:= nil;
  pOwner:= TJSONObject.ParseJSONValue(pJson);
  if (pOwner is TJSONObject) and (TJSONObject(pOwner).GetValue('rows') is TJSONArray) then
    Result:= TJSONArray(TJSONObject(pOwner).GetValue('rows'));
end;

{ The byte count a files.size cell records. 2.1 STAMPHASH stores a size read inside the write time's
  second ("unsettled") as -(size + 1) so the next run hashes the file; the fixture is indexed right after
  it is written, so either form can appear. -1 when the cell is not a number. }
function DecodedSize(const pCell: string): Int64;
begin
  var V: Int64;
  if not TryStrToInt64(pCell, V) then Exit(-1);
  Result:= if V < 0 then -V - 1 else V;
end;

{ Q 'sizes': the number of files rows whose size is missing or differs from the file on disk, with the BAD= lines. }
function SizesReport(pFx: TC4Fx; const pDb: string): string;
begin
  var Bad: Integer:= 0;
  var Lines: string:= '';
  var Owner: TJSONValue:= nil;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, 'SELECT path, size FROM files'), Owner);
    if Rows <> nil then
      for var R: TJSONValue in Rows do
      begin
        var Path: string:= TJSONArray(R).Items[0].Value;
        var SizeV: TJSONValue:= TJSONArray(R).Items[1];
        if (SizeV is TJSONNull) or not TFile.Exists(Path) or (DecodedSize(SizeV.Value) <> TFile.GetSize(Path)) then
        begin
          Inc(Bad);
          Lines:= Lines + 'BAD=' + ExtractFileName(Path) + ' ' + (if SizeV is TJSONNull then 'None' else SizeV.Value) + #10;
        end;
      end;
  finally
    Owner.Free;
  end;
  Result:= Lines + 'BAD_COUNT=' + IntToStr(Bad) + #10;
end;

{ Q 'sym': SYM=<count of symbols named Fresh>. }
function SymReport(pFx: TC4Fx; const pDb: string): string;
begin
  var Owner: TJSONValue:= nil;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, 'SELECT COUNT(*) FROM symbols WHERE name = ''Fresh'''), Owner);
    Result:= 'SYM=' + (if (Rows <> nil) and (Rows.Count > 0) then TJSONArray(Rows.Items[0]).Items[0].Value else '') + #10;
  finally
    Owner.Free;
  end;
end;

{ Q 'size2': SIZE2=<size of uTwo.pas>, empty after = when NULL. }
function Size2Report(pFx: TC4Fx; const pDb: string): string;
begin
  var Owner: TJSONValue:= nil;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, 'SELECT size FROM files WHERE path LIKE ''%uTwo.pas'''), Owner);
    var V: string:= '';
    if (Rows <> nil) and (Rows.Count > 0) and (TJSONArray(Rows.Items[0]).Items[0] is not TJSONNull) then
      V:= IntToStr(DecodedSize(TJSONArray(Rows.Items[0]).Items[0].Value));
    Result:= 'SIZE2=' + V + #10;
  finally
    Owner.Free;
  end;
end;

procedure TDLT4fs14IndexStampFastPathTest.SetupFixture;
const
  PAUSE_MS = 1100;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-stampfast');
  try
    for var N: string in ['uOne', 'uTwo', 'uThree'] do WriteUnit(Fx, N);
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('idx.sqlite');
    TT14.Idx(Fx, Src, Db, []);
    var S1: string:= SizesReport(Fx, Db);
    FRec.Add('1: every files row carries the size of its file', TT14.Rx(S1, 'BAD_COUNT=0'), S1);

    var O2: string:= TT14.Idx(Fx, Src, Db, []).Both;
    FRec.Add('2: a run with nothing changed parses nothing', TT14.Parsed(O2) = 0, O2);

    Sleep(PAUSE_MS);
    WriteUnit(Fx, 'uOne', 'procedure Fresh;');
    var O3: string:= TT14.Idx(Fx, Src, Db, []).Both;
    FRec.Add('3: a changed file is re-parsed', TT14.Parsed(O3) = 1, O3);
    var Sym: string:= SymReport(Fx, Db);
    FRec.Add('3: and its new declaration is in the index', TT14.Rx(Sym, 'SYM=1'), Sym);

    TT4.Exec(Db, 'UPDATE files SET size = NULL WHERE path LIKE ''%uTwo.pas''');
    var O4: string:= TT14.Idx(Fx, Src, Db, []).Both;
    FRec.Add('4: a row with no recorded size is still up to date (full test)', TT14.Parsed(O4) = 0, O4);
    var S2: string:= Size2Report(Fx, Db);
    FRec.Add('4: and the full test records the size', TT14.Rx(S2, 'SIZE2=\d+'), S2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14IndexStampFastPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14IndexStampFastPathTest.T1IndexStampFastPathCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexStampFastPathCheck', ['1: every files row carries the size of its file', '2: a run with nothing changed parses nothing',
    '3: a changed file is re-parsed', '3: and its new declaration is in the index', '4: a row with no recorded size is still up to date (full test)',
    '4: and the full test records the size']);
  TDUnitX.RegisterTestFixture(TDLT4fs14IndexStampFastPathTest);

end.
