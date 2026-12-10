unit DLT.T4as4.V152ExtincPerInclusion;

/// <summary>Twin of run_v152_EXTINC_per_inclusion.ps1: an include file is indexed once per define context of its host (symbols per inclusion), calls inside the include resolve to the host whose branch is active, and two hosts with the same defines share one row.</summary>
/// <remarks>Same 9 checks as the runner: the fixture folder v152-EXTINC is copied, one spawned `index --project --library-db none`, spawned `query --exact --json` and `query find-callers --resolved` reads. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_EXTINC_per_inclusion.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V152ExtincPerInclusionTest = class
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
    procedure T4PerInclusionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common;

/// Signatures of the symbols called pName that were declared in the include file pLeaf, sorted.
function IncSigs(pFx: TC4Fx; const pDb, pName, pLeaf: string): TArray<string>;
begin
  Result:= nil;
  var Txt: string:= TT4.Go(pFx, ['query', '--name', pName, '--db', pDb, '--exact', '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(V, 'name'), pName) and SameText(ExtractFileName(C4Str(V, 'file').Replace('/', '\')), pLeaf) then
          Result:= Result + [C4Str(V, 'signature')];
  finally
    J.Free;
  end;
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

function Joined(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

/// Call sites `leaf:line` of the resolved callers of pName that sit under the target heading pTarget.
function ResolvedSites(pFx: TC4Fx; const pDb, pName, pTarget: string): TArray<string>;
begin
  Result:= nil;
  var Cur: string:= '';
  var Head: TRegEx:= TRegEx.Create('^\s{2}(\S+):\s*$');
  var Site: TRegEx:= TRegEx.Create('\(([^()]+):(\d+)\)');
  for var L: string in TT4.Go(pFx, ['query', 'find-callers', '--name', pName, '--db', pDb, '--resolved']).StdOut.Split([#10]) do
  begin
    var Line: string:= L.TrimRight([#13]);
    var M: TMatch:= Head.Match(Line);
    if M.Success then
    begin
      Cur:= M.Groups[1].Value;
      Continue;
    end;
    if SameText(Cur, pTarget) then
    begin
      var S: TMatch:= Site.Match(Line);
      if S.Success then
        Result:= Result + [ExtractFileName(S.Groups[1].Value.Replace('/', '\')) + ':' + S.Groups[2].Value];
    end;
  end;
end;

function Count(const pSites: TArray<string>; const pWanted: string): Integer;
begin
  Result:= 0;
  for var S: string in pSites do
    if SameText(S, pWanted) then
      Inc(Result);
end;

function CountLike(const pSites: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var S: string in pSites do
    if S.ToLower.StartsWith(pPrefix.ToLower) then
      Inc(Result);
end;

procedure TDLT4as4V152ExtincPerInclusionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4extinc');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v152-EXTINC', 'fx');
    var Db: string:= Fx.P('ex.sqlite');
    var Ix: TDLProcResult:= TT4.Go(Fx, ['index', '--project', Fx.P('fx\ExProj.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('index exit 0', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var X: TArray<string>:= IncSigs(Fx, Db, 'X', 'ExShared.inc');
    FRec.Add('T control: X is declared in ExShared.inc', Length(X) >= 1, IntToStr(Length(X)));
    FRec.Add('T X exists once per define context: Double + Integer', Joined(X) = 'Double,Integer', Joined(X));
    var T: TArray<string>:= IncSigs(Fx, Db, 'TShape', 'ExShared.inc');
    FRec.Add('T TShape exists once per define context: Double + Integer', Length(T) = 2, IntToStr(Length(T)) + ': ' + Joined(T));
    var AA: TArray<string>:= ResolvedSites(Fx, Db, 'PingA', 'ExA.PingA');
    var BA: TArray<string>:= ResolvedSites(Fx, Db, 'PingA', 'ExB.PingA');
    var BB: TArray<string>:= ResolvedSites(Fx, Db, 'PingB', 'ExB.PingB');
    var AB: TArray<string>:= ResolvedSites(Fx, Db, 'PingB', 'ExA.PingB');
    FRec.Add('C host ExA (COMPILE1): ExA.PingA is called from ExBody.inc:4', Count(AA, 'ExBody.inc:4') = 1, Joined(AA));
    FRec.Add('C host ExB (no define): ExB.PingB is called from ExBody.inc:6', Count(BB, 'ExBody.inc:6') = 1, Joined(BB));
    FRec.Add('C host ExA: ExA.PingB is NOT called from the include (inactive branch there)', CountLike(AB, 'ExBody.inc:') = 0, Joined(AB));
    FRec.Add('C host ExB: ExB.PingA is NOT called from the include (inactive branch there)', CountLike(BA, 'ExBody.inc:') = 0, Joined(BA));
    var Y: TArray<string>:= IncSigs(Fx, Db, 'Y', 'ExTwin.inc');
    FRec.Add('W twin (ExC + ExD, both COMPILE1): Y exists exactly once, Integer', Joined(Y) = 'Integer', IntToStr(Length(Y)) + ': ' + Joined(Y));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V152ExtincPerInclusionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V152ExtincPerInclusionTest.T4PerInclusionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4PerInclusionCheck', ['index exit 0', 'T control: X is declared in ExShared.inc', 'T X exists once per define context: Double + Integer',
    'T TShape exists once per define context: Double + Integer', 'C host ExA (COMPILE1): ExA.PingA is called from ExBody.inc:4', 'C host ExB (no define): ExB.PingB is called from ExBody.inc:6',
    'C host ExA: ExA.PingB is NOT called from the include (inactive branch there)', 'C host ExB: ExB.PingA is NOT called from the include (inactive branch there)',
    'W twin (ExC + ExD, both COMPILE1): Y exists exactly once, Integer']);
  TDUnitX.RegisterTestFixture(TDLT4as4V152ExtincPerInclusionTest);

end.
