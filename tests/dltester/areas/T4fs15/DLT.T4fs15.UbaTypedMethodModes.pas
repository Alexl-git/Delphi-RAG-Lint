unit DLT.T4fs15.UbaTypedMethodModes;

/// <summary>Twin of run_uba_typed_method_modes.ps1 (lane 145 L-D, survey row 7): used-before-assignment on a METHOD call's argument, with the receiver's
/// static type from index fact F1 (ref_types). With the table a var/out argument position in every applicable overload withdraws the read (17 TRIGGERS
/// not reported). Since 2.8 an unknown callee proves no read: without the table the triggers are silent too, and of the 17 CONTROLS ten are reported with
/// the table and six without it. With no index at all the rule still reports them. The liveness findings
/// (write-only-local, overwrite-before-read) are equal with and without the table.</summary>
/// <remarks>Twin of run_uba_typed_method_modes.ps1. 74 checks, one per Check of the runner including the loop expansions (17 x 2 trigger, 17 x 2 control; 1.69 READ169: chomonym1 moved from control to trigger -- the homonym TDup is now decided by the unit's uses, which name only uUtDupA),
/// each with the runner's own condition (name lists are lower-cased and unique, compares case-insensitive as -contains / -match / -eq). The fixture units
/// are the runner's here-strings in tests\dltester\areas\T4fs15\fixtures (*.fix, so no indexer picks them up as units). The control DB is a copy of the
/// scratch DB with ref_types dropped by the engine's sqlite3.dll; nothing real is touched. lint-all runs with the repo's rules folder. Not thread-safe.
/// Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_typed_method_modes.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15UbaTypedMethodModesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check label of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15UbaModesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  ID_SETUP1 = 'SETUP the control DB really has no ref_types';
  ID_SETUP2 = 'SETUP the DB has ref_types rows';
  ID_NOIDX1 = 'NOINDEX the rule is on (cbare1 reported)';
  ID_NOIDX2 = 'NOINDEX a trigger stays reported';
  ID_LIVE1 = 'LIVENESS overwrite-before-read and write-only-local fired';
  ID_LIVE2 = 'LIVENESS byte-equal with and without the table';
  Triggers: array[0..16] of string = ('tdirect1', 'toutparam1', 'tinherited1', 'tdotted1', 'tcallrecv1', 'tagree1', 'tarity1', 'trecfield1',
    'tnamedarr1', 'ttwovar1', 'tintf1', 'trecrecv1', 'tinif1', 'tcasefold1', 'tarity3', 'tforward1',
    'chomonym1');
  Controls: array[0..16] of string = ('cconst1', 'cbyval1', 'cdiffer1', 'chidden1', 'chelper1', 'cnosuch1', 'cunknown1',
    'cfieldcall1', 'cother1', 'cselfidx1', 'cderef1', 'cptridx1', 'cclsfield1', 'cnested1', 'calso1', 'cbare1', 'cdflt1');
  SILENT_OFF = ' is NOT reported with no ref_types table (2.8: an unknown callee proves no read)';
  { 2.8: the callee takes the argument by var or cannot be found: no read is proven. Since 2.9 an untyped const (cconst1) is a proven read. }
  SilentBoth: array[0..6] of string = ('cdiffer1', 'chidden1', 'chelper1', 'cnosuch1', 'cunknown1', 'cfieldcall1', 'cdflt1');
  { The read is in the routine itself, so the answer needs no callee. }
  NoCallInvolved: array[0..5] of string = ('cselfidx1', 'cderef1', 'cptridx1', 'cclsfield1', 'cnested1', 'cbare1');

function TableEnd(const pName: string): string;
begin
  Result:= if MatchText(pName, SilentBoth) then ' is NOT reported with the table (2.8: no read is proven)' else ' is reported with the table';
end;

function NoTableEnd(const pName: string): string;
begin
  Result:= if MatchText(pName, NoCallInvolved) then ' is reported with no table' else ' is NOT reported with no table (2.8: no read is proven)';
end;

function FixText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\T4fs15\fixtures\' + pName), TEncoding.ASCII);
end;

function Contains(const pList: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pName) then Exit(True);
end;

/// The runner's Reported: the lower-cased unique names of `used-before-assignment: Local "x"` findings.
function Reported(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, 'used-before-assignment: Local "(\w+)"') do
    if not Contains(Result, M.Groups[1].Value.ToLower) then Result:= Result + [M.Groups[1].Value.ToLower];
  TArray.Sort<string>(Result, TComparer<string>.Construct(function(const A, B: string): Integer begin Result:= CompareText(A, B); end));
end;

/// The runner's Liveness: the trimmed write-only-local / overwrite-before-read lines, sorted.
function Liveness(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'write-only-local|overwrite-before-read', [roIgnoreCase]) then Result:= Result + [L.Trim];
  TArray.Sort<string>(Result, TComparer<string>.Construct(function(const A, B: string): Integer begin Result:= CompareText(A, B); end));
end;

/// The runner's ConvertFrom-Json ...rows[0][0] as an int; an unparsable answer raises (the runner's Stop).
function FirstCell(const pJson: string): Integer;
begin
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if J = nil then raise EJSONException.Create('sql --json did not parse: ' + pJson);
    Result:= StrToIntDef(((J.GetValue<TJSONArray>('rows').Items[0] as TJSONArray).Items[0]).Value, 0);
  finally
    J.Free;
  end;
end;

function JoinWith(const pList: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pList);
end;

procedure TDLT4fs15UbaTypedMethodModesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-uba');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var Rules: string:= TDLPaths.Repo('rules');
    TFile.WriteAllText(TPath.Combine(Src, 'uUtTypes.pas'), FixText('uba_uUtTypes.fix'), TEncoding.ASCII);
    for var U: string in ['uUtDupA', 'uUtDupB'] do
      TFile.WriteAllText(TPath.Combine(Src, U + '.pas'), FixText('uba_dup.fix').Replace('{0}', U), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Src, 'uUtUse.pas'), FixText('uba_uUtUse.fix'), TEncoding.ASCII);

    var Db: string:= TT4fDb.Guard(Fx.P('ut.sqlite'));
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    var Old: string:= TT4fDb.Guard(Fx.P('ut-notable.sqlite'));
    TFile.Copy(Db, Old);
    Assert.AreEqual(0, TS8Sql.Exec(Old, 'DROP TABLE ref_types'), 'DROP TABLE ref_types failed on ' + Old);
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types''']).Both;
    FRec.Add(ID_SETUP1, TRegEx.IsMatch(Gone, '\b0 row', [roIgnoreCase]), Gone);
    var JsonText: string:= TT3.Go(Fx, ['sql', '--db', Db, '--query', 'SELECT count(*) AS n FROM ref_types', '--json']).Both;
    var RowsN: Integer:= FirstCell(JsonText);
    FRec.Add(ID_SETUP2, RowsN > 0, IntToStr(RowsN));

    var OnText: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--quiet']).Both;
    var OffText: string:= TT3.Go(Fx, ['lint-all', '--db', Old, '--rules-dir', Rules, '--quiet']).Both;
    var BareText: string:= TT3.Go(Fx, ['lint', TPath.Combine(Src, 'uUtUse.pas'), '--rules-dir', Rules]).Both;
    var OnRp: TArray<string>:= Reported(OnText);
    var Off: TArray<string>:= Reported(OffText);
    var Bare: TArray<string>:= Reported(BareText);

    for var T: string in Triggers do
    begin
      FRec.Add('T ' + T + ' is NOT reported with the table (the fill line)', not Contains(OnRp, T));
      FRec.Add('T ' + T + SILENT_OFF, not Contains(Off, T));
    end;
    for var C: string in Controls do
    begin
      FRec.Add('C ' + C + TableEnd(C), Contains(OnRp, C) <> MatchText(C, SilentBoth));
      FRec.Add('C ' + C + NoTableEnd(C), Contains(Off, C) = MatchText(C, NoCallInvolved));
    end;
    FRec.Add(ID_NOIDX1, Contains(Bare, 'cbare1'), JoinWith(Bare, ','));
    FRec.Add(ID_NOIDX2, Contains(Bare, 'tdirect1') and Contains(Bare, 'tdotted1'), JoinWith(Bare, ','));
    var LOn: TArray<string>:= Liveness(OnText);
    var LOff: TArray<string>:= Liveness(OffText);
    var LOnJoined: string:= JoinWith(LOn, ' ');
    FRec.Add(ID_LIVE1, TRegEx.IsMatch(LOnJoined, 'cover1', [roIgnoreCase]) and TRegEx.IsMatch(LOnJoined, 'cwrite1', [roIgnoreCase]), JoinWith(LOn, ' | '));
    FRec.Add(ID_LIVE2, SameText(JoinWith(LOn, #10), JoinWith(LOff, #10)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15UbaTypedMethodModesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15UbaTypedMethodModesTest.T1S15UbaModesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [ID_SETUP1, ID_SETUP2];
  for var T: string in Triggers do
    Result:= Result + ['T ' + T + ' is NOT reported with the table (the fill line)', 'T ' + T + SILENT_OFF];
  for var C: string in Controls do
    Result:= Result + ['C ' + C + TableEnd(C), 'C ' + C + NoTableEnd(C)];
  Result:= Result + [ID_NOIDX1, ID_NOIDX2, ID_LIVE1, ID_LIVE2];
end;

initialization
  TC4Registry.Add('T1S15UbaModesCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15UbaTypedMethodModesTest);

end.
