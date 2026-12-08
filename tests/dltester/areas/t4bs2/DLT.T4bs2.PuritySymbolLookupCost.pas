unit DLT.T4bs2.PuritySymbolLookupCost;

/// <summary>Twin of run_purity_symbol_lookup_cost.ps1 (DTEST4B slice 2, 1.68): purity stage cost: a profiled incremental re-index of a generated 8 x 150 routine project prints the symbol-lookup line, looks up >= 1000 symbols at < 0.15 ms mean with at most 5 % single-row fetches, and the incremental purity verdicts equal a --rebuild.</summary>
/// <remarks>Spawned engine (DRAGLINT_PROFILE=1 for the profiled spawn only). The generated fixture is written under a scratch folder. The 0.15 ms ceiling is the runner threshold, unchanged; it is wall-clock dependent under machine load (as in the runner). Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_symbol_lookup_cost.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2PuritySymbolLookupCostTest = class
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
    procedure T1PuritySymbolLookupCostCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  System.Classes,
  DLT.T4bs2.Common;

const
  UnitCount = 8;
  RoutineCount = 150;
  MaxMsPerLookup = 0.15;
  MinLookups = 1000;
  MsPerSec = 1000.0;
  SingleRowDivisor = 20;
  VerdictQuery = 'SELECT s.qualified_name, f.effect_free, f.effect_summary, f.effect_witness FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE ifnull(f.body_loc,0) > 0 ORDER BY s.qualified_name';

function VerdictRows(pFx: TC4Fx; const pDb: string): TArray<string>;
begin
  var R: TArray<string>:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--json', '--limit', '100000', '--query', VerdictQuery]).StdOut;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(Txt.IndexOf('{')));
  try
    var Rows: TJSONValue:= (if J <> nil then J.FindValue('rows') else nil);
    if Rows is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Rows) do
      begin
        var Cells: TArray<string>:= nil;
        for var C: TJSONValue in TJSONArray(Row) do
          Cells:= Cells + [(if C is TJSONNull then '' else C.Value)];
        R:= R + [string.Join('|', Cells)];
      end;
  finally
    J.Free;
  end;
  Result:= R;
end;

procedure WriteGenerated(pFx: TC4Fx);
begin
  var DprUses: TArray<string>:= nil;
  for var U: Integer:= 1 to UnitCount do
  begin
    var Decl: TStringBuilder:= TStringBuilder.Create;
    var Impl: TStringBuilder:= TStringBuilder.Create;
    try
      for var R: Integer:= 1 to RoutineCount do
      begin
        Decl.AppendLine(Format('function U%dR%d(pIn%d: Integer): Integer;', [U, R, R]));
        Impl.AppendLine(Format('function U%dR%d(pIn%d: Integer): Integer;', [U, R, R]));
        Impl.AppendLine('var');
        Impl.AppendLine(Format('  LA%d, LB%d: Integer;', [R, R]));
        Impl.AppendLine('begin');
        Impl.AppendLine(Format('  LA%d := pIn%d + 1;', [R, R]));
        Impl.AppendLine(Format('  LB%d := LA%d * pIn%d;', [R, R, R]));
        if R > 1 then
          Impl.AppendLine(Format('  LB%d := LB%d + U%dR%d(LA%d);', [R, R, U, R - 1, R]));
        Impl.AppendLine(Format('  Result := LA%d + LB%d;', [R, R]));
        Impl.AppendLine('end;');
        Impl.AppendLine('');
      end;
      pFx.Put(Format('uGen%d.pas', [U]), Format('unit uGen%d;'#10#10'interface'#10#10, [U]) + Decl.ToString + #10'implementation'#10#10 + Impl.ToString + 'end.'#10);
    finally
      Impl.Free;
      Decl.Free;
    end;
    DprUses:= DprUses + [Format('  uGen%d in ''uGen%d.pas''', [U, U])];
  end;
  pFx.Put('App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, DprUses) + ';'#10'begin'#10'end.'#10);
end;

procedure TDLT4bs2PuritySymbolLookupCostTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2purlookup');
  try
    WriteGenerated(Fx);
    var Dpr: string:= Fx.P('App.dpr');
    var Db: string:= Fx.P('App.sqlite');
    var Ref: string:= Fx.P('Ref.sqlite');
    TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    Fx.Put('uGen1.pas', Fx.Text('uGen1.pas') + '{ changed }'#13#10);
    var Prof: string:= TT3.Profiled(Fx, ['index', '--project', Dpr, '--db', Db]);
    var M: TMatch:= TRegEx.Match(Prof, 'symbol lookups (\d+): single-row fetches (\d+) in ([\d.]+)s, per-file preload (\d+) row\(s\) in ([\d.]+)s');
    FRec.Add('V the profiled re-index printed the symbol-lookup line', M.Success, 'lines=' + string.Join(' || ', TT4.LinesMatching(Prof, '^purity: scan')) + ' len=' + IntToStr(Length(Prof)));
    if M.Success then
    begin
      var N: Integer:= StrToInt(M.Groups[1].Value);
      var SingleRows: Integer:= StrToInt(M.Groups[2].Value);
      var Secs: Double:= StrToFloat(M.Groups[3].Value, TFormatSettings.Invariant) + StrToFloat(M.Groups[5].Value, TFormatSettings.Invariant);
      FRec.Add('P1 POSITIVE CONTROL the stage looked up >= 1000 symbols', N >= MinLookups, M.Value);
      var Ms: Double:= (if N > 0 then Secs * MsPerSec / N else MaxDouble);
      FRec.Add('C1 mean symbol-load cost per lookup is below 0.15 ms', Ms < MaxMsPerLookup, Format('%.3f ms %s', [Ms, M.Value], TFormatSettings.Invariant));
      FRec.Add('C2 single-row fetches are at most 5% of lookups (the per-file preload serves the rest)', SingleRows * SingleRowDivisor <= N, M.Value);
    end;
    TT3.Go(Fx, ['index', '--project', Dpr, '--db', Ref, '--rebuild']);
    var A: TArray<string>:= VerdictRows(Fx, Db);
    var B: TArray<string>:= VerdictRows(Fx, Ref);
    FRec.Add('E1 POSITIVE CONTROL both databases hold the fixture''s routines', (Length(A) >= UnitCount * RoutineCount) and (Length(B) >= UnitCount * RoutineCount), Format('%d / %d', [Length(A), Length(B)]));
    var Diff: Integer:= 0;
    var First: string:= '';
    for var I: Integer:= 0 to Max(High(A), High(B)) do
      if (I > High(A)) or (I > High(B)) or (A[I] <> B[I]) then
      begin
        Inc(Diff);
        if First = '' then
          First:= (if I <= High(A) then A[I] else '<none>') + ' || ' + (if I <= High(B) then B[I] else '<none>');
      end;
    FRec.Add('E1 incremental purity verdicts equal a --rebuild', Diff = 0, Format('%d differing row(s) %s', [Diff, First]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2PuritySymbolLookupCostTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2PuritySymbolLookupCostTest.T1PuritySymbolLookupCostCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1PuritySymbolLookupCostCheck', [
    'V the fixture index was built', 'V the profiled re-index printed the symbol-lookup line', 'P1 POSITIVE CONTROL the stage looked up >= 1000 symbols',
    'C1 mean symbol-load cost per lookup is below 0.15 ms', 'C2 single-row fetches are at most 5% of lookups (the per-file preload serves the rest)',
    'E1 POSITIVE CONTROL both databases hold the fixture''s routines', 'E1 incremental purity verdicts equal a --rebuild']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2PuritySymbolLookupCostTest);

end.
