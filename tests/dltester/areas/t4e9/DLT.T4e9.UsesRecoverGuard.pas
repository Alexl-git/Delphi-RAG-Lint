unit DLT.T4e9.UsesRecoverGuard;

/// <summary>Twin of run_uses_recover_guard.ps1: lane 148-HP: `uses-recover` recovers the uses edges of units that have no source in the index from vendor .hpp headers and a dcc map (FixLibA direct, FixLibB through the header, FixLibC map-only, NoHdrLib without header), with positive controls (no --library-db, no --map) and the exit codes of a bad flag / missing --hpp-dir / missing --map.</summary>
/// <remarks>No compile at test time: the fixture tests\fixtures\uses-recover is captured text (the runner's header claims the FIXDCC class only for the regeneration recipe), so nothing goes through the compiler gate. Project and library fixtures are indexed into scratch DBs; the engine on the process route (TT4e9Fx). The `without --library-db` control runs exactly as the runner does (the engine's default library). 27 checks -> 27 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_recover_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9UsesRecoverGuardTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9UsesRecoverGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.DateUtils,
  DLT.Paths,
  DLT.T4e9.Common;

const
  FIXTURE = 'tests\fixtures\uses-recover';
  NAMES: array[0..26] of string = (
    'setup: project fixture indexed', 'setup: library fixture indexed',
    '1 exit 0', '1 json parses', '1 FixLibA is a direct sourceless unit', '1 FixLibA used by Probe.dpr', '1 FixLibA header found',
    '1 FixLibA confirmed by the map', '1 FixLibA -> FixLibB sourceless', '1 FixLibA -> FixRtl library', '1 System/SysInit dropped',
    '1 FixLibA has no implementation edge to FixLibC', '1 FixLibB reached through the header', '1 FixLibB -> FixRtl library',
    '1 FixRtl is not reported as sourceless', '1 FixLibC (implementation-only) is map_only', '1 map_only holds nothing else',
    '1 NoHdrLib listed under no_header', '1 exactly 2 units recovered',
    '2 FixRtl turns sourceless without the library DB', '3 in_map is null without --map', '3 map_only is empty without --map',
    '4 text names FixLibA -> FixLibB', '4 unknown flag exits 3', '4 no --hpp-dir exits 2', '4 missing --hpp-dir dir exits 2',
    '4 missing --map file exits 2');

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

function Arr(pJ: TJSONValue; const pKey: string): TJSONArray;
begin
  Result:= nil;
  if pJ is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
    if V is TJSONArray then
      Result:= TJSONArray(V);
  end;
end;

function Str(pJ: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pJ is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
    if (V <> nil) and (V is not TJSONNull) then
      Result:= V.Value;
  end;
end;

// the first element of pArr whose "unit" is pName (PowerShell -eq, case-insensitive); nil when none
function FindUnit(pArr: TJSONArray; const pName: string): TJSONValue;
begin
  Result:= nil;
  if pArr <> nil then
    for var E: TJSONValue in pArr do
      if SameText(Str(E, 'unit'), pName) then
        Exit(E);
end;

// elements of pArr with "unit" = pName and, when pStatus <> '', "status" = pStatus
function CountUnit(pArr: TJSONArray; const pName, pStatus: string): Integer;
begin
  Result:= 0;
  if pArr <> nil then
    for var E: TJSONValue in pArr do
      if SameText(Str(E, 'unit'), pName) and ((pStatus = '') or SameText(Str(E, 'status'), pStatus)) then
        Inc(Result);
end;

function StrIn(pArr: TJSONArray; const pItem: string): Boolean;
begin
  Result:= False;
  if pArr <> nil then
    for var E: TJSONValue in pArr do
      if SameText(E.Value, pItem) then
        Exit(True);
end;

function Len(pArr: TJSONArray): Integer;
begin
  Result:= (if pArr = nil then 0 else pArr.Count);
end;

function IsNull(pJ: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pJ is TJSONObject then TJSONObject(pJ).GetValue(pKey) else nil);
  Result:= (V = nil) or (V is TJSONNull);
end;

function IsTrue(pJ: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pJ is TJSONObject then TJSONObject(pJ).GetValue(pKey) else nil);
  Result:= (V is TJSONTrue);
end;

procedure TDLT4e9UsesRecoverGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9usesrec');
  try
    try
      var Fix: string:= TDLPaths.Repo(FIXTURE);
      var ProjDb: string:= Fx.P('proj.sqlite');
      var LibDb: string:= Fx.P('lib.sqlite');
      var Hpp: string:= TPath.Combine(Fix, 'hpp');
      var Map: string:= TPath.Combine(Fix, 'map\Probe.map');
      Fx.OutOnly:= True;
      var Nope: string:= Fx.P('nope');
      var R: TC4Res:= Fx.Run(['index', TPath.Combine(Fix, 'src'), '--db', ProjDb]);
      FRec.Add(NAMES[0], R.Code = 0, 'exit ' + R.Code.ToString);
      R:= Fx.Run(['index', TPath.Combine(Fix, 'rtlsrc'), '--db', LibDb]);
      FRec.Add(NAMES[1], R.Code = 0, 'exit ' + R.Code.ToString);

      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--map', Map, '--json']);
      FRec.Add(NAMES[2], R.Code = 0, 'exit ' + R.Code.ToString);
      FRec.Add(NAMES[3], R.J <> nil, R.Out);
      if R.J <> nil then
      begin
        var Units: TJSONArray:= Arr(R.J, 'units');
        var A: TJSONValue:= FindUnit(Units, 'FixLibA');
        var B: TJSONValue:= FindUnit(Units, 'FixLibB');
        var AUses: TJSONArray:= Arr(A, 'uses');
        FRec.Add(NAMES[4], (A <> nil) and (Str(A, 'reach') = 'direct'), R.Out);
        FRec.Add(NAMES[5], (A <> nil) and StrIn(Arr(A, 'used_by'), 'Probe.dpr'), R.Out);
        FRec.Add(NAMES[6], (A <> nil) and Str(A, 'header').EndsWith('FixLibA.hpp', True), Str(A, 'header'));
        FRec.Add(NAMES[7], (A <> nil) and IsTrue(A, 'in_map'), R.Out);
        FRec.Add(NAMES[8], CountUnit(AUses, 'FixLibB', 'sourceless') > 0, R.Out);
        FRec.Add(NAMES[9], CountUnit(AUses, 'FixRtl', 'library') > 0, R.Out);
        FRec.Add(NAMES[10], (CountUnit(AUses, 'System', '') + CountUnit(AUses, 'SysInit', '')) = 0, R.Out);
        FRec.Add(NAMES[11], CountUnit(AUses, 'FixLibC', '') = 0, R.Out);
        FRec.Add(NAMES[12], (B <> nil) and (Str(B, 'reach') = 'header'), R.Out);
        FRec.Add(NAMES[13], (B <> nil) and (CountUnit(Arr(B, 'uses'), 'FixRtl', 'library') = 1), R.Out);
        FRec.Add(NAMES[14], CountUnit(Units, 'FixRtl', '') = 0, R.Out);
        FRec.Add(NAMES[15], StrIn(Arr(R.J, 'map_only'), 'FixLibC'), R.Out);
        FRec.Add(NAMES[16], Len(Arr(R.J, 'map_only')) = 1, R.Out);
        FRec.Add(NAMES[17], CountUnit(Arr(R.J, 'no_header'), 'NoHdrLib', '') = 1, R.Out);
        FRec.Add(NAMES[18], Len(Units) = 2, 'units ' + Len(Units).ToString);
      end
      else
        for var I: Integer:= 4 to 18 do  // dl:ok magic-literal@6236, large-magic-number@6236 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          FRec.Add(NAMES[I], False, 'not reached: no JSON');

      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--map', Map, '--json']);
      var Rtl: TJSONValue:= FindUnit(Arr(R.J, 'units'), 'FixRtl');
      FRec.Add(NAMES[19], (Rtl <> nil) and (Str(Rtl, 'reach') = 'header'), R.Out.Trim);

      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--json']);
      var A3: TJSONValue:= FindUnit(Arr(R.J, 'units'), 'FixLibA');
      FRec.Add(NAMES[20], (A3 <> nil) and IsNull(A3, 'in_map'), R.Out.Trim);
      FRec.Add(NAMES[21], (R.J <> nil) and (Len(Arr(R.J, 'map_only')) = 0), R.Out.Trim);

      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--map', Map]);
      FRec.Add(NAMES[22], (R.Code = 0) and C4Rx(R.Out, 'FixLibA') and C4Rx(R.Out, 'FixLibB'), R.Out.Trim);
      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--bogus']);
      FRec.Add(NAMES[23], R.Code = 3, 'exit ' + R.Code.ToString);  // dl:ok magic-literal@bfd7 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      R:= Fx.Run(['uses-recover', '--db', ProjDb]);
      FRec.Add(NAMES[24], R.Code = 2, 'exit ' + R.Code.ToString);
      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--hpp-dir', Nope]);
      FRec.Add(NAMES[25], R.Code = 2, 'exit ' + R.Code.ToString);
      R:= Fx.Run(['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--map', Fx.P('nope.map')]);
      FRec.Add(NAMES[26], R.Code = 2, 'exit ' + R.Code.ToString);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9UsesRecoverGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9UsesRecoverGuardTest.TT4e9UsesRecoverGuardCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9UsesRecoverGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9UsesRecoverGuardTest);

end.