unit DLT.T4ds5.UnitUsageDegrades;

/// <summary>Twin of run_unit_usage_degrades.ps1: query unit-usage --unit U (no --in) answers with the importer list when U exports are not in the open index (exit 0, file and line named, reference counts NOT computed, never DEAD IMPORT, JSON exports_known=false with no ref_count key); a unit whose exports are indexed keeps the full counts; an unknown unit still exits 2; --help states which form exits 2.</summary>
/// <remarks>19 runner checks -> 19 tests, 1:1 (ids = the runner Check names). Spawned engine; fixture tests\autotest\fixtures\unitusage copied. The runner's stderr file is not part of the asserted text, so Ask returns stdout only. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_usage_degrades.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnitUsageDegradesTest = class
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
    procedure T1UnitUsageDegradesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  IDS: array[0..18] of string = (
    'the absent unit HAS a uses row',
    'and NO symbol of its own in this index',
    'it exits 0 instead of 2',
    'and names the importing file',
    'with the uses line number',
    'and says the exports are not in this DB',
    'and says reference counts were NOT computed',
    'CONTROL: it never says DEAD IMPORT (that would be an artefact, not a fact)',
    'the JSON form parses',
    'JSON: exports_known is false',
    'CONTROL: JSON carries NO ref_count key -- an unmeasured 0 must not be readable as measured',
    'exits 0',
    'reports the export count (the normal shape)',
    'and REAL reference counts, not the degraded note',
    'still exits 2 -- "degrade" must not become "never fail"',
    'and still says so',
    'the banner mentions unit-usage at all (scan is not vacuous)',
    'it does not still say the project DB alone exits 2',
    'and it says which form DOES exit 2');

/// <summary>The runner's Ask: stdout only (stderr went to a file), CRLF folded to LF; the exit code comes back in pCode.</summary>
function Ask(pFx: TC4Fx; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  pCode:= R.ExitCode;
  Result:= R.StdOut.Replace(#13#10, #10);
end;

procedure TDLT4ds5UnitUsageDegradesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unitusagedeg');
  try
    Fx.CopyFixture('tests\autotest\fixtures\unitusage', 'src');
    var Db: string:= Fx.P('unitusage.sqlite');
    TT5.Code(Fx, ['index', Fx.P('src'), '--db', Db]);
    var C: Integer;
    var Rows: string:= Ask(Fx, ['sql', '--db', Db, '--query', 'select count(*) as n from unit_uses where unit_name_norm=''zzabsentlibunit'''], C);
    FRec.Add(IDS[0], TT5.Rx(Rows, '\b1\b'), Rows);
    var Syms: string:= Ask(Fx, ['query', '--name', 'ZzAbsentLibUnit', '--db', Db, '--exact'], C);
    FRec.Add(IDS[1], TT5.Rx(Syms, '0 match'), Syms);
    var Deg: string:= Ask(Fx, ['query', 'unit-usage', '--unit', 'ZzAbsentLibUnit', '--db', Db], C);
    FRec.Add(IDS[2], C = 0, 'exit=' + IntToStr(C));
    FRec.Add(IDS[3], TT5.Rx(Deg, 'uUuConsumer\.pas'), Deg);
    FRec.Add(IDS[4], TT5.Rx(Deg, 'line \d+'), Deg);
    FRec.Add(IDS[5], TT5.Rx(Deg, 'exports not in this DB'), Deg);
    FRec.Add(IDS[6], TT5.Rx(Deg, 'NOT computed'), Deg);
    FRec.Add(IDS[7], not TT5.Rx(Deg, 'DEAD IMPORT'), Deg);
    var DegJson: string:= Ask(Fx, ['query', 'unit-usage', '--unit', 'ZzAbsentLibUnit', '--db', Db, '--json'], C);
    var Row: TJSONObject:= nil;
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(DegJson);
    try
      if (Doc is TJSONArray) and (TJSONArray(Doc).Count > 0) and (TJSONArray(Doc).Items[0] is TJSONObject) then
        Row:= TJSONObject(TJSONArray(Doc).Items[0])
      else if Doc is TJSONObject then
        Row:= TJSONObject(Doc);
      FRec.Add(IDS[8], Row <> nil, DegJson);
      var Known: TJSONValue:= (if Row <> nil then Row.GetValue('exports_known') else nil);
      FRec.Add(IDS[9], (Known is TJSONBool) and not TJSONBool(Known).AsBoolean, DegJson);
      FRec.Add(IDS[10], (Row <> nil) and (Row.GetValue('ref_count') = nil), DegJson);
    finally
      Doc.Free;
    end;
    var Full: string:= Ask(Fx, ['query', 'unit-usage', '--unit', 'uUuLib', '--db', Db], C);
    FRec.Add(IDS[11], C = 0, 'exit=' + IntToStr(C));
    FRec.Add(IDS[12], TT5.Rx(Full, 'export\(s\)\)'), Full);
    FRec.Add(IDS[13], TT5.Rx(Full, 'ref\(s\) to \d+ export\(s\)') and not TT5.Rx(Full, 'NOT computed'), Full);
    var None: string:= Ask(Fx, ['query', 'unit-usage', '--unit', 'ZzNobodyImportsThis', '--db', Db], C);
    FRec.Add(IDS[14], C = 2, 'exit=' + IntToStr(C));
    FRec.Add(IDS[15], TT5.Rx(None, 'no interface-section symbols found'), None);
    var Help: string:= Ask(Fx, ['--help'], C);
    FRec.Add(IDS[16], TT5.Rx(Help, 'unit-usage'));
    FRec.Add(IDS[17], not TT5.Rx(Help, 'with the project DB alone it exits 2'));
    FRec.Add(IDS[18], TT5.Rx(Help, 'only the --in form exits 2'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnitUsageDegradesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnitUsageDegradesTest.T1UnitUsageDegradesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitUsageDegradesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnitUsageDegradesTest);

end.