unit DLT.T4ds5.UnitUsageProjectWide;

/// <summary>Twin of run_unit_usage_project_wide.ps1: query unit-usage --unit U with no --in answers project-wide: exactly the importers of A.Lib (a real consumer with refs, a DEAD IMPORT, no file that imports nothing), the A.Lib / B.Lib tail-name collision keeps the importer sets apart, per-file and project-wide modes agree file by file, an unknown unit errors without a fabricated zero, and --json agrees with the text output.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (ids = the runner Check names). Spawned engine; six fixture units written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_usage_project_wide.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnitUsageProjectWideTest = class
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
    procedure T1UnitUsageProjectWideCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  IDS: array[0..15] of string = (
    'fixture indexed',
    'the query returned rows at all',
    'exactly the two A.Lib importers are listed',
    'the real consumer is reported as referencing',
    'the importer that references nothing is a DEAD IMPORT',
    'a file that imports nothing is absent',
    'an A.Lib query does not list the B.Lib importer',
    'a B.Lib query lists exactly its own importer',
    'UsesAndRefs.pas: per-file and project-wide agree',
    'UsesOnly.pas: per-file and project-wide agree',
    'it exits non-zero',
    'it says the unit is not indexed',
    'and it does NOT claim zero importers',
    '--json emits a parseable array',
    '--json lists the same file count',
    '--json marks the dead import referenced:false');

type
  TWideRow = record
    Name: string;
    Refs: Integer;
  end;

function Wide(pFx: TC4Fx; const pDb, pUnit: string): TArray<TWideRow>;
begin
  Result:= nil;
  for var L: string in TT5.Both(pFx, ['query', 'unit-usage', '--unit', pUnit, '--db', pDb]).Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s{2}(\S.*?\.(?:pas|dpr))\s+uses\(([a-z]+)\)\s+(DEAD IMPORT|(\d+) ref)', [roIgnoreCase]);
    if M.Success then
    begin
      var R: TWideRow;
      R.Name:= TPath.GetFileName(M.Groups[1].Value);
      R.Refs:= (if M.Groups[3].Value = 'DEAD IMPORT' then 0 else StrToInt(M.Groups[4].Value));
      Result:= Result + [R];
    end;
  end;
end;

function NamesOf(const pRows: TArray<TWideRow>): TArray<string>;
begin
  Result:= nil;
  for var R: TWideRow in pRows do
    Result:= Result + [R.Name];
  TArray.Sort<string>(Result);
end;

function PerFileUsed(pFx: TC4Fx; const pDb, pFile, pUnit: string): Integer;
begin
  Result:= -1;
  for var L: string in TT5.Both(pFx, ['query', 'unit-usage', '--in', pFx.P('src\' + pFile), '--unit', pUnit, '--db', pDb]).Replace(#13#10, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^(\d+) of (\d+) export\(s\) referenced', [roIgnoreCase]);
    if M.Success then
      Exit(StrToInt(M.Groups[1].Value));
  end;
end;

function RefsOf(const pRows: TArray<TWideRow>; const pName: string): Integer;
begin
  Result:= -1;
  for var R: TWideRow in pRows do
    if R.Name = pName then
      Exit(R.Refs);
end;

function Has(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= TArray.IndexOf<string>(pNames, pName) >= 0;
end;

procedure TDLT4ds5UnitUsageProjectWideTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unitusagepro');
  try
    TT5.Put(Fx, 'src\A.Lib.pas', TT5.Src(['unit A.Lib;', '', 'interface', '', 'type', '  TAlpha = class', '  public',
      '    procedure Ping;', '  end;', '', 'procedure AlphaHelper;', '', 'implementation', '', 'procedure TAlpha.Ping;',
      'begin', 'end;', '', 'procedure AlphaHelper;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\B.Lib.pas', TT5.Src(['unit B.Lib;', '', 'interface', '', 'type', '  TBeta = class', '  public',
      '    procedure Pong;', '  end;', '', 'implementation', '', 'procedure TBeta.Pong;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\UsesAndRefs.pas', TT5.Src(['unit UsesAndRefs;', '', 'interface', '', 'procedure Go;', '', 'implementation', '',
      'uses', '  A.Lib;', '', 'procedure Go;', 'var', '  X: TAlpha;', 'begin', '  X := TAlpha.Create;', '  try', '    X.Ping;',
      '    AlphaHelper;', '  finally', '    X.Free;', '  end;', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\UsesOnly.pas', TT5.Src(['unit UsesOnly;', '', 'interface', '', 'procedure Idle;', '', 'implementation', '',
      'uses', '  A.Lib;', '', 'procedure Idle;', 'begin', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\UsesOther.pas', TT5.Src(['unit UsesOther;', '', 'interface', '', 'procedure Beta;', '', 'implementation', '',
      'uses', '  B.Lib;', '', 'procedure Beta;', 'var', '  Y: TBeta;', 'begin', '  Y := TBeta.Create;', '  try', '    Y.Pong;',
      '  finally', '    Y.Free;', '  end;', 'end;', '', 'end.']));
    TT5.Put(Fx, 'src\NoUses.pas', TT5.Src(['unit NoUses;', '', 'interface', '', 'procedure Alone;', '', 'implementation', '',
      'procedure Alone;', 'begin', 'end;', '', 'end.']));
    var Db: string:= Fx.P('wide.sqlite');
    TT5.Both(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(IDS[0], TFile.Exists(Db));
    var A: TArray<TWideRow>:= Wide(Fx, Db, 'A.Lib');
    var ANames: TArray<string>:= NamesOf(A);
    FRec.Add(IDS[1], Length(A) > 0, 'a zero here reads as "nothing uses this unit"');
    FRec.Add(IDS[2], string.Join(',', ANames) = 'UsesAndRefs.pas,UsesOnly.pas', 'got: ' + string.Join(', ', ANames));
    FRec.Add(IDS[3], RefsOf(A, 'UsesAndRefs.pas') > 0, 'refs=' + IntToStr(RefsOf(A, 'UsesAndRefs.pas')));
    FRec.Add(IDS[4], RefsOf(A, 'UsesOnly.pas') = 0, 'refs=' + IntToStr(RefsOf(A, 'UsesOnly.pas')));
    FRec.Add(IDS[5], not Has(ANames, 'NoUses.pas'));
    FRec.Add(IDS[6], not Has(ANames, 'UsesOther.pas'), 'A.Lib importers: ' + string.Join(', ', ANames));
    var BNames: TArray<string>:= NamesOf(Wide(Fx, Db, 'B.Lib'));
    FRec.Add(IDS[7], string.Join(',', BNames) = 'UsesOther.pas', 'got: ' + string.Join(', ', BNames));
    for var K: Integer:= 0 to 1 do
    begin
      var Nm: string:= (if K = 0 then 'UsesAndRefs.pas' else 'UsesOnly.pas');
      var N: Integer:= PerFileUsed(Fx, Db, Nm, 'A.Lib');
      var P: Integer:= RefsOf(A, Nm);
      FRec.Add(IDS[8 + K], ((N > 0) = (P > 0)) and (N >= 0), 'per-file says ' + IntToStr(N) + ' export(s) referenced, project-wide says ' + IntToStr(P) + ' ref(s)');
    end;
    var Unk: TDLProcResult:= TT3.Go(Fx, ['query', 'unit-usage', '--unit', 'NoSuchUnitAtAll', '--db', Db]);
    FRec.Add(IDS[10], Unk.ExitCode <> 0, 'exit=' + IntToStr(Unk.ExitCode));
    FRec.Add(IDS[11], TT5.Rx(Unk.Both, 'no interface-section symbols found'), Unk.Both);
    FRec.Add(IDS[12], not TT5.Rx(Unk.Both, 'importing file\(s\) reference it'), Unk.Both);
    var JsonLine: string:= '';
    for var L: string in TT5.Both(Fx, ['query', 'unit-usage', '--unit', 'A.Lib', '--db', Db, '--json']).Replace(#13#10, #10).Split([#10]) do
      if L.StartsWith('[') then
      begin
        JsonLine:= L;
        Break;
      end;
    var Arr: TJSONValue:= TJSONObject.ParseJSONValue(JsonLine);
    try
      FRec.Add(IDS[13], Arr is TJSONArray, JsonLine);
      FRec.Add(IDS[14], (Arr is TJSONArray) and (TJSONArray(Arr).Count = Length(A)), JsonLine);
      var Dead: Integer:= 0;
      var DeadOk: Boolean:= False;
      if Arr is TJSONArray then
        for var E: TJSONValue in TJSONArray(Arr) do
          if TT5.Str(E, 'file').EndsWith('UsesOnly.pas', True) then
          begin
            Inc(Dead);
            var Ref: TJSONValue:= TJSONObject(E).GetValue('referenced');
            DeadOk:= ((Ref = nil) or (Ref is TJSONNull) or ((Ref is TJSONBool) and not TJSONBool(Ref).AsBoolean)) and (TT5.Str(E, 'ref_count') = '0');
          end;
      FRec.Add(IDS[15], (Dead = 1) and DeadOk, JsonLine);
    finally
      Arr.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnitUsageProjectWideTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnitUsageProjectWideTest.T1UnitUsageProjectWideCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitUsageProjectWideCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnitUsageProjectWideTest);

end.