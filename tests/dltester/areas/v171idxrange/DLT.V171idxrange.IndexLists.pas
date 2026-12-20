unit DLT.V171idxrange.IndexLists;

/// <summary>INBOX-index-range-length-relation item 2 (the console's command list):
/// `for Group in BuildGroups(FForms, ..) do for I in Group.Items do FForms[I]` is silent when every value the
/// called routine puts into that field is an index of the array it was given, in another unit (lint --db) or
/// in the same one. Controls that must still fire: an index one too far, a second list from elsewhere, a list
/// handed to another routine, groups of another array, the array shortened in the loop, the group
/// overwritten, groups from a parameter; and the cross-unit shape without an index.</summary>
/// <remarks>Fixtures areas\v171idxrange\fixtures\uGroups.txt, uUse.txt; lines are found by their // G1 ..
/// markers. Category v171idxrange.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>index-possibly-out-of-range checks for index lists built by another routine.</summary>
  [TestFixture]
  [Category('v171idxrange')]
  TDLTV171idxrangeIndexListsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes and lints the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure IndexListCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

const
  CFixtures = 'tests\dltester\areas\v171idxrange\fixtures\';
  CRule = 'index-possibly-out-of-range';
  CSilentOther = 'G1 a list another unit built from the array is silent';
  CSilentOwn = 'G2 a list a routine of this unit built from the array is silent';
  CNoIndex = 'C0 control: without an index the other unit is unknown and G1 fires';
  CControls: array[0..6] of string = ('C1 control: an index one too far fires', 'C2 control: a second list from elsewhere fires',
    'C3 control: a list handed to another routine fires', 'C4 control: groups of another array fire',
    'C5 control: the array shortened in the loop fires', 'C6 control: the group overwritten fires',
    'C7 control: groups from a parameter fire');

/// <summary>How many findings of the rule sit on a fixture line carrying the marker pMarker.</summary>
function CountAt(const pLines: TArray<string>; const pMarker: string; const pAll: TArray<TTwinFind>): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = CRule) and (F.Line >= 1) and (F.Line <= Length(pLines)) and pLines[F.Line - 1].Contains('// ' + pMarker) then
      Inc(Result);
end;

procedure TDLTV171idxrangeIndexListsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v171idxrange');
  try
    Fx.Put('uGroups.pas', TFile.ReadAllText(TDLPaths.Repo(CFixtures + 'uGroups.txt'), TEncoding.ASCII));
    Fx.Put('uUse.pas', TFile.ReadAllText(TDLPaths.Repo(CFixtures + 'uUse.txt'), TEncoding.ASCII));
    Fx.Put('drag-lint.json', '{}');
    var Src: string:= Fx.P('uUse.pas');
    var Lines: TArray<string>:= TFile.ReadAllLines(Src);
    var Alone: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint', Src, '--rule', CRule]);
    FRec.Add(CNoIndex, CountAt(Lines, 'G1', Alone) = 1, 'findings=' + IntToStr(Length(Alone)));
    var Db: string:= Fx.P('idx.sqlite');
    TT46.Ix(Fx, Fx.Work, Db);
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint', Src, '--db', Db, '--rule', CRule]);
    var Det: string:= 'findings=' + IntToStr(Length(All));
    FRec.Add(CSilentOther, CountAt(Lines, 'G1', All) = 0, Det);
    FRec.Add(CSilentOwn, CountAt(Lines, 'G2', All) = 0, Det);
    for var S: string in CControls do
      FRec.Add(S, CountAt(Lines, S.Substring(0, 2), All) = 1, Det);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV171idxrangeIndexListsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV171idxrangeIndexListsTest.IndexListCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('IndexListCheck', [CSilentOther, CSilentOwn, CNoIndex, CControls[0], CControls[1], CControls[2],
    CControls[3], CControls[4], CControls[5], CControls[6]]);
  TDUnitX.RegisterTestFixture(TDLTV171idxrangeIndexListsTest);

end.
