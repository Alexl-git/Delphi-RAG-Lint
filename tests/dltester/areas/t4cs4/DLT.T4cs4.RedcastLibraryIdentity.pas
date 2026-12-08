unit DLT.T4cs4.RedcastLibraryIdentity;

/// <summary>Twin of run_redcast_library_identity.ps1 (lane 149 RT item 2, v162 CASTLIB): redundant-cast with a stand-in platform LIBRARY index. A cast to a type that lives in the library is an identity cast when the operand has that same type; each marked line of tests\fixtures\refactor\redcastlib\RcLibUse.pas (FIX / REFUSE kind / NONE) gets its outcome; without the library the class cast and the intrinsic cast (Integer) are refused type-not-indexed; a name two library units declare stays refused; the lint rule reports the var-parameter library cast; the marker comparer sees a dropped fix.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. The stand-in library DB is built by `index` from the fixture's own lib folder inside the scratch folder; no platform library DB is read or written. Plans are dry runs (spawned engine). Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_redcast_library_identity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4RedcastLibraryIdentityTest = class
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
    procedure T1RedcastLibCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common;

type
  TS4Map = TDictionary<Integer, string>;

const
  ID_I1 = 'I1 the stand-in library indexes';
  ID_I2 = 'I2 the project indexes';
  ID_L3 = 'L3 control: the markers hold FIX, NONE and REFUSE';
  ID_D1 = 'D1 every marked line gets its outcome with the library';
  ID_L1 = 'L1 control: without the library the class cast is refused type-not-indexed';
  ID_L2 = 'L2 control: a name two library units declare stays refused';
  ID_L5 = 'L5 control: without the library an intrinsic cast (Integer) stays refused type-not-indexed';
  ID_A1 = 'A1 the lint rule reports the var-parameter library cast (OperatorList.pas:380 shape)';
  ID_L4 = 'L4 control: the comparer sees a dropped fix';
  REFUSE_NI = 'REFUSE type-not-indexed';

/// <summary>The runner's Read-Markers: line number -> FIX | NONE | REFUSE kind.</summary>
function ReadMarkers(const pPath: string): TS4Map;
begin
  Result:= TS4Map.Create;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    var M: TMatch:= TRegEx.Match(L, '//\s*(FIX|NONE|REFUSE\s+[a-z-]+)\s*$');
    if M.Success then
      Result.AddOrSetValue(N, TRegEx.Replace(M.Groups[1].Value, '\s+', ' '));
  end;
end;

/// <summary>The runner's Outcomes: line number -> FIX | REFUSE kind of one plan.</summary>
function Outcomes(const pPlanJson: string): TS4Map;
begin
  Result:= TS4Map.Create;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pPlanJson);
  try
    if J = nil then
      Exit;
    for var F: TJSONObject in C4Objs(J, 'fixes') do
      Result.AddOrSetValue(C4Int(F, 'line'), 'FIX');
    for var F: TJSONObject in C4Objs(J, 'refused') do
      Result.AddOrSetValue(C4Int(F, 'line'), 'REFUSE ' + C4Str(F, 'kind'));
  finally
    J.Free;
  end;
end;

/// <summary>The runner's Compare-Map (case-sensitive).</summary>
function CompareMap(const pWant, pGot: TS4Map): TArray<string>;
begin
  Result:= nil;
  for var W: TPair<Integer, string> in pWant do
  begin
    var Wanted: string:= (if W.Value = 'NONE' then '' else W.Value);
    var Have: string;
    if not pGot.TryGetValue(W.Key, Have) then
      Have:= '';
    if Wanted <> Have then
      Result:= Result + ['line ' + IntToStr(W.Key) + ': want [' + Wanted + '] got [' + Have + ']'];
  end;
  for var G: TPair<Integer, string> in pGot do
    if not pWant.ContainsKey(G.Key) then
      Result:= Result + ['line ' + IntToStr(G.Key) + ': unmarked [' + G.Value + ']'];
end;

/// <summary>The smallest line whose marker is pWanted; 0 when none.</summary>
function FirstLineOf(const pMap: TS4Map; const pWanted: string): Integer;
begin
  Result:= 0;
  for var P: TPair<Integer, string> in pMap do
    if (P.Value = pWanted) and ((Result = 0) or (P.Key < Result)) then
      Result:= P.Key;
end;

function Lookup(const pMap: TS4Map; pLine: Integer): string;
begin
  if not pMap.TryGetValue(pLine, Result) then
    Result:= '';
end;

procedure TDLT4cs4RedcastLibraryIdentityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4redcastlib');
  try
    Fx.CopyFixture('tests\fixtures\refactor\redcastlib', 'p');
    var Lib: string:= Fx.P('p\lib.sqlite');
    var Db: string:= Fx.P('p\p.sqlite');
    var Proj: string:= Fx.P('p\RcLib.dproj');
    var Use: string:= Fx.P('p\RcLibUse.pas');
    var I1: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('p\lib'), '--db', Lib, '--library-db', 'none']);
    FRec.Add(ID_I1, I1.ExitCode = 0, 'exit ' + IntToStr(I1.ExitCode));
    var I2: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', Lib]);
    FRec.Add(ID_I2, I2.ExitCode = 0, 'exit ' + IntToStr(I2.ExitCode));
    var Want: TS4Map:= ReadMarkers(Use);
    var Got: TS4Map:= nil;
    var G2: TS4Map:= nil;
    var Dropped: TS4Map:= nil;
    try
      var Fixes, Nones, Refuses: Integer;
      Fixes:= 0;
      Nones:= 0;
      Refuses:= 0;
      for var V: string in Want.Values do
      begin
        if V = 'FIX' then
          Inc(Fixes)
        else if V = 'NONE' then
          Inc(Nones)
        else if V.StartsWith('REFUSE') then
          Inc(Refuses);
      end;
      FRec.Add(ID_L3, (Fixes > 0) and (Nones > 0) and (Refuses >= 2), 'fix=' + IntToStr(Fixes) + ' none=' + IntToStr(Nones) + ' refuse=' + IntToStr(Refuses));
      Got:= Outcomes(TT3.Go(Fx, ['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', Db, '--project', Proj, '--library-db', Lib, '--format', 'json']).StdOut);
      var Bad: TArray<string>:= CompareMap(Want, Got);
      FRec.Add(ID_D1, Length(Bad) = 0, #10 + string.Join(#10, Bad));
      G2:= Outcomes(TT3.Go(Fx, ['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', Db, '--project', Proj, '--library-db', 'none', '--format', 'json']).StdOut);
      var LcLine: Integer:= FirstLineOf(Want, 'FIX');
      FRec.Add(ID_L1, Lookup(G2, LcLine) = REFUSE_NI, Lookup(G2, LcLine));
      var TwinLine: Integer:= FirstLineOf(Want, REFUSE_NI);
      FRec.Add(ID_L2, Lookup(Got, TwinLine) = REFUSE_NI, Lookup(Got, TwinLine));
      var Src: TArray<string>:= TFile.ReadAllLines(Use);
      var IntLine: Integer:= 0;
      var VarLine: Integer:= 0;
      for var P: TPair<Integer, string> in Want do
      begin
        if (P.Value = 'FIX') and C4Rx(Src[P.Key - 1], 'Integer\(N\)') and ((IntLine = 0) or (P.Key < IntLine)) then
          IntLine:= P.Key;
        if C4Rx(Src[P.Key - 1], 'TLibCls\(pA\)') and ((VarLine = 0) or (P.Key < VarLine)) then
          VarLine:= P.Key;
      end;
      FRec.Add(ID_L5, (IntLine > 0) and (Lookup(G2, IntLine) = REFUSE_NI), 'line ' + IntToStr(IntLine) + ' [' + Lookup(G2, IntLine) + ']');
      var Lo: string:= TT3.Go(Fx, ['lint', Use, '--db', Db, '--library-db', Lib, '--rule', 'redundant-cast']).Both;
      var Hits: Integer:= 0;
      for var L: string in Lo.Replace(#13#10, #10).Split([#10]) do
        if C4Rx(L, ':' + IntToStr(VarLine) + ':\d+\s+\[hint\] redundant-cast') then
          Inc(Hits);
      FRec.Add(ID_A1, Hits = 1, Lo);
      Dropped:= TS4Map.Create(Got);
      Dropped.Remove(LcLine);
      FRec.Add(ID_L4, Length(CompareMap(Want, Dropped)) > 0, '');
    finally
      Dropped.Free;
      G2.Free;
      Got.Free;
      Want.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4RedcastLibraryIdentityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4RedcastLibraryIdentityTest.T1RedcastLibCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RedcastLibCheck', [ID_I1, ID_I2, ID_L3, ID_D1, ID_L1, ID_L2, ID_L5, ID_A1, ID_L4]);
  TDUnitX.RegisterTestFixture(TDLT4cs4RedcastLibraryIdentityTest);

end.
