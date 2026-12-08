unit DLT.T4ds5.UnitUsesOriginColumns;

/// <summary>Twin of run_unit_uses_origin_columns.ps1: unit_uses.origin_path and unit_uses.include_line (N-06 T3): a fresh index of tests\fixtures\cyclefix\incuses has both columns, IncA.pas holds its IncB row (positive control) and every inline row reads NULL for both columns.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). PARTIAL: the runner optional -OldExe arm (6 checks: an old-engine DB is read before migration, then gains both columns and idx_unit_uses_origin) is not twinned because it needs an old engine build; the runner runs without it by default. Spawned engine; NULL is read as an empty sql cell. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_uses_origin_columns.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnitUsesOriginColumnsTest = class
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
    procedure T1UnitUsesOriginColumnsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  IDS: array[0..4] of string = (
    'fresh index exits 0',
    'fresh unit_uses has origin_path + include_line',
    'positive control: IncA.pas has its IncB row',
    'IncA.pas inline rows: origin_path NULL',
    'IncA.pas inline rows: include_line NULL');

function ColumnCount(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= 0;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(pFx, ['schema', '--db', pDb, '--format', 'json']).StdOut);
  try
    var Tables: TJSONValue:= (if Doc is TJSONObject then TJSONObject(Doc).GetValue('tables') else nil);
    if Tables is TJSONArray then
      for var T: TJSONValue in TJSONArray(Tables) do
        if TT5.Str(T, 'name') = 'unit_uses' then
        begin
          var Cols: TJSONValue:= TJSONObject(T).GetValue('columns');
          if Cols is TJSONArray then
            for var C: TJSONValue in TJSONArray(Cols) do
              if (TT5.Str(C, 'name') = 'origin_path') or (TT5.Str(C, 'name') = 'include_line') then
                Inc(Result);
        end;
  finally
    Doc.Free;
  end;
end;

procedure TDLT4ds5UnitUsesOriginColumnsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unitusesorig');
  try
    Fx.CopyFixture('tests\fixtures\cyclefix\incuses', 'incuses');
    var Db: string:= Fx.P('fresh.sqlite');
    var Rc: Integer:= TT5.Code(Fx, ['index', '--project', Fx.P('incuses\IncUses.dproj'), '--db', Db]);
    FRec.Add(IDS[0], Rc = 0, 'rc=' + IntToStr(Rc));
    var N: Integer:= ColumnCount(Fx, Db);
    FRec.Add(IDS[1], N = 2, 'got ' + IntToStr(N));
    var A: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT u.unit_name, u.origin_path, u.include_line FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%IncA.pas''');
    FRec.Add(IDS[2], A.CountWhere(['unit_name', 'IncB']) = 1, 'rows=' + IntToStr(A.Count));
    var Origin: Integer:= 0;
    var Line: Integer:= 0;
    for var R: Integer:= 0 to A.Count - 1 do
    begin
      if A.Cell(R, 'origin_path') <> '' then
        Inc(Origin);
      if A.Cell(R, 'include_line') <> '' then
        Inc(Line);
    end;
    FRec.Add(IDS[3], Origin = 0, 'rows=' + IntToStr(A.Count));
    FRec.Add(IDS[4], Line = 0, 'rows=' + IntToStr(A.Count));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnitUsesOriginColumnsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnitUsesOriginColumnsTest.T1UnitUsesOriginColumnsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitUsesOriginColumnsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnitUsesOriginColumnsTest);

end.