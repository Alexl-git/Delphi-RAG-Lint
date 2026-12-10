unit DLT.Fp1682.Tails;

/// <summary>1.68.2 lane FP: the wording of overwrite-before-read, and hides-ancestor-virtual on a private method. Fixture tests\lint\fp1682 (two units, one scratch index).</summary>
/// <remarks>
/// /// <para>overwrite-before-read: a store replaced by a later store says "overwritten before it is read"; a last store nobody
/// reads says "never read afterwards"; both still fire.</para>
/// <para>hides-ancestor-virtual: a private or strict private method of a descendant is invisible to a caller and hides
/// nothing, so it is silent; a visible method of the same shape still fires.</para>
/// <para>Findings are mapped to routines by the last `procedure` / `function` header above each line. Category fp1682.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>1.68.2 FP-lane rule fixes and their positive controls.</summary>
  [TestFixture]
  [Category('fp1682')]
  TDLTFp1682TailsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Fp1682Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

const
  CObr = 'overwrite-before-read';
  CHid = 'hides-ancestor-virtual';

  CHidSilent: array[0..1] of string = ('Render', 'Draw');
  CHidFire: array[0..0] of string = ('Paint');

/// <summary>Per routine of one fixture unit: the messages of one rule's findings, joined with '|'.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The scratch index.</param>
/// <param name="pUnit">The fixture unit file name.</param>
/// <param name="pRule">The rule id.</param>
/// <returns>Routine name to messages; the caller frees it.</returns>
function MsgByRoutine(pFx: TC4Fx; const pDb, pUnit, pRule: string): TDictionary<string, string>;
begin
  var Src: string:= pFx.P(pUnit);
  var Found: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint', Src, '--db', pDb, '--rule', pRule]);
  var Lines: TArray<string>:= TFile.ReadAllLines(Src);
  var Owner: TArray<string>:= nil;
  SetLength(Owner, Length(Lines) + 1);
  var Cur: string:= '';
  for var I: Integer:= 0 to High(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^(procedure|function)\s+([\w.]+)');
    if M.Success then
      Cur:= M.Groups[2].Value;
    Owner[I + 1]:= Cur;
  end;
  Result:= TDictionary<string, string>.Create;
  for var F: TTwinFind in Found do
    if (F.Rule = pRule) and (F.Line >= 1) and (F.Line <= High(Owner)) then
    begin
      var Old: string;
      if not Result.TryGetValue(Owner[F.Line], Old) then
        Old:= '';
      Result.AddOrSetValue(Owner[F.Line], Old + F.Msg + '|');
    end;
end;

/// <summary>The messages recorded for one routine, '' when none.</summary>
/// <param name="pBy">Routine to messages.</param>
/// <param name="pKey">Routine name.</param>
/// <returns>The joined messages.</returns>
function MsgOf(pBy: TDictionary<string, string>; const pKey: string): string;
begin
  if not pBy.TryGetValue(pKey, Result) then
    Result:= '';
end;

procedure TDLTFp1682TailsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('fp1682');
  try
    Fx.CopyFixture('tests\lint\fp1682');
    Fx.Put('drag-lint.json', '{}');
    var Db: string:= Fx.P('fp1682.sqlite');
    TT46.Ix(Fx, Fx.Work, Db);
    var By: TDictionary<string, string>:= MsgByRoutine(Fx, Db, 'Fp1682Obr.pas', CObr);
    try
      var A: string:= MsgOf(By, 'OverwrittenPlain');
      FRec.Add('obr: OverwrittenPlain says overwritten', A.Contains('overwritten before it is read'), 'msg: ' + A);
      var B: string:= MsgOf(By, 'NeverReadAfterwards');
      FRec.Add('obr: NeverReadAfterwards still fires', B <> '', 'not reported');
      FRec.Add('obr: NeverReadAfterwards says never read, not overwritten',
        B.Contains('never read afterwards') and not B.Contains('overwritten'), 'msg: ' + B);
    finally
      By.Free;
    end;
    By:= MsgByRoutine(Fx, Db, 'Fp1682Hides.pas', CHid);
    try
      var All: string:= string.Join('', By.Values.ToArray);
      for var S: string in CHidSilent do
        FRec.Add('hid: silent for private ' + S, not All.Contains('"' + S + '"'), 'reported: ' + All);
      for var S: string in CHidFire do
        FRec.Add('hid: fires for visible ' + S, All.Contains('"' + S + '"'), 'not reported: ' + All);
    finally
      By.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTFp1682TailsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTFp1682TailsTest.T1Fp1682Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids, in the order SetupFixture records them.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    L.Add('obr: OverwrittenPlain says overwritten');
    L.Add('obr: NeverReadAfterwards still fires');
    L.Add('obr: NeverReadAfterwards says never read, not overwritten');
    for var S: string in CHidSilent do
      L.Add('hid: silent for private ' + S);
    for var S: string in CHidFire do
      L.Add('hid: fires for visible ' + S);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

initialization
  TC4Registry.Add('T1Fp1682Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTFp1682TailsTest);

end.
