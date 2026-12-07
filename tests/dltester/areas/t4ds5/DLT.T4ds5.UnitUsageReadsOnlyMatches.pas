unit DLT.T4ds5.UnitUsageReadsOnlyMatches;

/// <summary>Twin of run_unit_usage_reads_only_matches.ps1: query unit-usage --unit U reads only the refs that can name U exports (DRAGLINT_PROFILE reports 3..6 refs read although the importer holds 60 unrelated calls) and the answer is unchanged (uUser references uLib through 2 exports, ref_count >= 3, counted through a call, a generic construction and a differently-cased name).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1 (ids = the runner Check names). Spawned engine with DRAGLINT_PROFILE=1 for the query and DRAGLINT_RULE_CACHE=0 for the index; the profile line is read from stderr, the JSON from stdout. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_usage_reads_only_matches.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnitUsageReadsOnlyMatchesTest = class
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
    procedure T1UnitUsageReadsOnlyMatchesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  Winapi.Windows,
  System.StrUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  IDS: array[0..2] of string = (
    'SANITY: fixture indexed',
    'U1 the refs read are only those naming an export (not the 60 unrelated calls)',
    'U2 the answer: uUser references uLib through 2 exports');
  NOISE_LINES = 60;
  READ_MIN = 3;
  READ_MAX = 6;


procedure TDLT4ds5UnitUsageReadsOnlyMatchesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unitusagerea');
  try
    TT5.Put(Fx, 'uLib.pas', TT5.Src(['unit uLib;', '', 'interface', '', 'type', '  TBox<T> = class', '  end;', '',
      'procedure DoThing;', '', 'implementation', '', 'procedure DoThing;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'uOther.pas', TT5.Src(['unit uOther;', '', 'interface', '', 'procedure Noise;', '', 'implementation', '',
      'procedure Noise;', 'begin', 'end;', '', 'end.']));
    var Noise: string:= DupeString('  Noise;'#10, NOISE_LINES);
    TT5.Put(Fx, 'uUser.pas', TT5.Src(['unit uUser;', '', 'interface', '', 'procedure Run;', '', 'implementation', '', 'uses',
      '  uLib, uOther;', '', 'procedure Run;', 'var', '  B: TObject;', 'begin', '  DoThing;', '  dothing;',
      '  B:= TBox<Integer>.Create;']) + Noise + TT5.Src(['end;', '', 'end.']));
    TT5.Put(Fx, 'P.dpr', TT5.Src(['program P;', '', 'uses', '  uLib in ''uLib.pas'',', '  uOther in ''uOther.pas'',',
      '  uUser in ''uUser.pas'';', '', 'begin', 'end.']));
    var Db: string:= Fx.P('p.sqlite');
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
    var Idx: TDLProcResult;
    try
      Idx:= TT3.Go(Fx, ['index', '--project', Fx.P('P.dpr'), '--db', Db]);
    finally
      SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
    end;
    FRec.Add(IDS[0], Idx.ExitCode = 0, Idx.Both);
    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
    var Q: TDLProcResult;
    try
      Q:= TT3.Go(Fx, ['query', 'unit-usage', '--unit', 'uLib', '--db', Db, '--json']);
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    end;
    var M: TMatch:= TRegEx.Match(Q.StdErr, 'unit-usage: (\d+) ref\(s\) read from (\d+) importing file', [roIgnoreCase]);
    var Read: Integer:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
    FRec.Add(IDS[1], InRange(Read, READ_MIN, READ_MAX), 'profile: ' + Q.StdErr);
    var Row: TJSONObject:= nil;
    var Rows: TJSONValue:= TJSONObject.ParseJSONValue(Q.StdOut);
    try
      var Hits: Integer:= 0;
      if Rows is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rows) do
          if TT5.Rx(TT5.Str(E, 'file'), 'uUser\.pas$') then
          begin
            Inc(Hits);
            Row:= TJSONObject(E);
          end;
      var Referenced: TJSONValue:= (if Hits = 1 then Row.GetValue('referenced') else nil);
      FRec.Add(IDS[2], (Hits = 1) and (Referenced is TJSONBool) and TJSONBool(Referenced).AsBoolean
        and (TT5.Str(Row, 'exports_used') = '2') and (StrToIntDef(TT5.Str(Row, 'ref_count'), 0) >= READ_MIN), Q.StdOut);
    finally
      Rows.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnitUsageReadsOnlyMatchesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnitUsageReadsOnlyMatchesTest.T1UnitUsageReadsOnlyMatchesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitUsageReadsOnlyMatchesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnitUsageReadsOnlyMatchesTest);

end.