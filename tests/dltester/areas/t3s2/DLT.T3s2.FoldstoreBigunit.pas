unit DLT.T3s2.FoldstoreBigunit;

/// <summary>Twin of run_v163_FOLDSTORE_bigunit.ps1 (1.63 FOLD-STORE F3 + F4, PERF items without a new fact): one big GENERATED unit (1600 classes) must parse in roughly linear time (T1: parse(N) / parse(N/4) &lt;= 10; linear = 4) and its in-place re-emit after a position-moving edit must write symbol_facts no slower than 3x a fresh index (T3: facts-put ratio), with rows identical to a fresh index of the edited text (T4: symbols, symbol_facts, data_flows) and the inherited-field-write fallback intact (T5: TB.SetIt writes_fields names fx).</summary>
/// <remarks>Same 6 checks as the runner (T1, T3, T4 x3, T5 -> 6 tests); T2 is the runner's INFO line (printed, not gated) and has no test. The check names carry the measured numbers in the runner, here they are in the failure detail. Phase times come from the engine's own DRAGLINT_PROFILE lines (INDEX PROFILE), set for the spawned `index --quiet` calls only, all on ONE engine folder. T3 also fails when the instrument line (facts-put) or the in-place path is missing, as the runner. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_FOLDSTORE_bigunit.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2FoldstoreBigunitTest = class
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
    procedure T1FoldstoreBigunitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  BigClasses = 1600;
  MaxScale = 10.0;
  MaxInPlace = 3.0;
  Tabs: array[0..2] of string = ('symbols', 'symbol_facts', 'data_flows');
  Ords: array[0..2] of string = ('id', 'symbol_id', 'symbol_id, dst_line, dst_col, dst_index, src_line, src_col, src_index');
  InhUnit = 'unit uInh;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TA = class(TObject)'#13#10'  protected'#13#10'    FX: Integer;'#13#10'  end;'#13#10 +
    '  TB = class(TA)'#13#10'  public'#13#10'    procedure SetIt(const A: Integer);'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure TB.SetIt(const A: Integer);'#13#10'begin'#13#10'  FX := A;'#13#10'end;'#13#10#13#10'end.'#13#10;

/// <summary>One `index --quiet` run with DRAGLINT_PROFILE=1; returns the phase seconds (INDEX PROFILE lines, last line of a phase wins) and the merged log.</summary>
function IndexProfiled(pFx: TC4Fx; const pDir, pDb: string; out pLog: string): TDictionary<string, Double>;
begin
  Result:= TDictionary<string, Double>.Create;
  pLog:= TT3s2.GoEnv(pFx, ['index', pDir, '--db', pDb, '--quiet'], ['DRAGLINT_PROFILE', '1']).Both;
  for var M: TMatch in TRegEx.Matches(pLog, '(?m)^[ \t]+(parse|open-tx|symbols|refs|facts-put|facts|TOTAL)[ \t]+([\d.]+) s') do
    Result.AddOrSetValue(M.Groups[1].Value, StrToFloat(M.Groups[2].Value, TFormatSettings.Invariant));
end;

/// <summary>Seconds of a phase; NaN when the run printed none.</summary>
function Phase(pDict: TDictionary<string, Double>; const pName: string): Double;
begin
  if not pDict.TryGetValue(pName, Result) then
    Result:= NaN;
end;

procedure TDLT3s2FoldstoreBigunitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2foldstore');
  try
    var Small: Integer:= Max(50, BigClasses div 4);  // dl:ok magic-literal@f393 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Text: string:= TT3s2.BigUnit(BigClasses);
    var Moved: string:= #13#10 + Text;
    var Log, LogA1: string;

    // T1 / T2: scaling of the parse phase, fresh index, N/4 vs N classes
    Fx.Put('small\u.pas', TT3s2.BigUnit(Small));
    var PS: TDictionary<string, Double>:= IndexProfiled(Fx, Fx.P('small'), Fx.P('small.sqlite'), Log);
    Fx.Put('fresh\u.pas', Moved);
    var PF: TDictionary<string, Double>:= IndexProfiled(Fx, Fx.P('fresh'), Fx.P('fresh.sqlite'), Log);
    var PA: TDictionary<string, Double>:= nil;
    try
      var OkS: Boolean:= (PS.Count > 0) and (PF.Count > 0);
      var RP: Double:= (if OkS and (Phase(PS, 'parse') > 0) then Phase(PF, 'parse') / Phase(PS, 'parse') else NaN);
      FRec.Add('T1 parse scaling x4 classes -> time ratio <= MaxScale (10)', RP <= MaxScale,
        Format('x%.1f; classes %d / %d: parse %.2fs / %.2fs', [RP, Small, BigClasses, Phase(PS, 'parse'), Phase(PF, 'parse')], TFormatSettings.Invariant));

      // T3 / T4: the same edited text, in place (index the original, then the position-moving edit)
      Fx.Put('inplace\u.pas', Text);
      IndexProfiled(Fx, Fx.P('inplace'), Fx.P('inplace.sqlite'), Log).Free;
      Fx.Put('inplace\u.pas', Moved);
      PA:= IndexProfiled(Fx, Fx.P('inplace'), Fx.P('inplace.sqlite'), LogA1);
      var Rw: TMatch:= TRegEx.Match(LogA1, 'in-place emit: (\d+) symbol row\(s\) rewritten');
      var HasPut: Boolean:= PA.ContainsKey('facts-put') and PF.ContainsKey('facts-put');
      var RI: Double:= (if HasPut and (Phase(PF, 'facts-put') > 0) then Phase(PA, 'facts-put') / Phase(PF, 'facts-put') else NaN);
      FRec.Add('T3 in-place / fresh facts-put <= MaxInPlace (3.0), instrument present, in-place path taken', HasPut and (RI <= MaxInPlace) and Rw.Success,
        Format('%.2f (instrument: %s, in-place path taken: %s)', [RI, BoolToStr(HasPut, True), BoolToStr(Rw.Success, True)], TFormatSettings.Invariant));
    finally
      PS.Free;
      PF.Free;
      PA.Free;
    end;
    for var I: Integer:= 0 to High(Tabs) do
    begin
      var A: string:= TT3s2.DumpRows(Fx, Fx.P('inplace.sqlite'), Tabs[I], Ords[I]);
      var B: string:= TT3s2.DumpRows(Fx, Fx.P('fresh.sqlite'), Tabs[I], Ords[I]);
      FRec.Add('T4 ' + Tabs[I] + ' in-place = fresh (all columns)', (A = B) and (A.Length > 0), Format('lenA=%d lenB=%d', [A.Length, B.Length]));
    end;

    // T5: inherited field write -> facts-inherited re-puts an existing symbol_facts row (the REPLACE fallback)
    Fx.Put('inh\u.pas', InhUnit);
    IndexProfiled(Fx, Fx.P('inh'), Fx.P('inh.sqlite'), Log).Free;
    Fx.Put('inh\u.pas', #13#10 + InhUnit);
    IndexProfiled(Fx, Fx.P('inh'), Fx.P('inh.sqlite'), Log).Free;
    var W: TTwinRows:= TT3.Sql(Fx, Fx.P('inh.sqlite'), 'SELECT f.writes_fields AS w FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.name = ''SetIt''');
    var WTxt: string:= (if W.Count > 0 then W.Cell(0, 'w') else '<no row>');
    FRec.Add('T5 inherited write survives the in-place re-emit (SetIt writes_fields names fx)', TRegEx.IsMatch(WTxt, '\bfx\b', [roIgnoreCase]), 'writes_fields=' + WTxt);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2FoldstoreBigunitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2FoldstoreBigunitTest.T1FoldstoreBigunitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FoldstoreBigunitCheck', ['T1 parse scaling x4 classes -> time ratio <= MaxScale (10)', 'T3 in-place / fresh facts-put <= MaxInPlace (3.0), instrument present, in-place path taken',
    'T4 symbols in-place = fresh (all columns)', 'T4 symbol_facts in-place = fresh (all columns)', 'T4 data_flows in-place = fresh (all columns)',
    'T5 inherited write survives the in-place re-emit (SetIt writes_fields names fx)']);
  TDUnitX.RegisterTestFixture(TDLT3s2FoldstoreBigunitTest);

end.
