unit DLT.Explpage.Map;

/// <summary>LayOutMap: layers, arrows and the limit of 40 boxes, on models made by hand.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The maps of the project explorer.</summary>
  [TestFixture]
  [Category('explpage')]
  TDLExplorerMapTest = class
  public
    /// <summary>A uses B uses C gives layers 2, 1, 0; the weights are the uses entries, calls alone give no arrow.</summary>
    [Test] procedure LayersFollowTheUses;
    /// <summary>The smaller direction of a pair is the back arrow; a cycle of three is a tangle in one layer.</summary>
    [Test] procedure BackArrowAndTangle;
    /// <summary>40 areas are 40 boxes of one map; 41 are grouped by folder, with at most 40 boxes.</summary>
    [Test] procedure GroupsAboveForty;
    /// <summary>41 areas of one folder cannot be grouped: 39 boxes and a list of the other two.</summary>
    [Test] procedure FlatProjectListsTheRest;
    /// <summary>A folder with sub-folders and areas of its own: every area can be reached.</summary>
    [Test] procedure DeepFoldersReachEveryArea;
    /// <summary>The arrow from A to B on a map of folders counts the links of all areas inside.</summary>
    [Test] procedure FolderArrowsAddUp;
  end;

implementation

uses
  System.SysUtils,
  DUnitX.Exceptions,
  DRagLint.Explorer.Types,
  DRagLint.Explorer.Map;

{ one area for each folder text, with one unit; a text 'a#x' is an area of folder 'a' }
function ModelOf(const pAreas: TArray<string>): TExplorerModel;
begin
  Result:= Default(TExplorerModel);
  SetLength(Result.Areas, Length(pAreas));
  SetLength(Result.Units, Length(pAreas));
  for var A:= 0 to High(pAreas) do
  begin
    Result.Units[A].Name:= 'U' + IntToStr(A);
    Result.Units[A].RelPath:= 'U' + IntToStr(A) + '.pas';
    Result.Units[A].Area:= A;
    Result.Areas[A].Id:= pAreas[A];
    Result.Areas[A].Name:= pAreas[A];
    Result.Areas[A].Folder:= pAreas[A].Split(['#'])[0];
    Result.Areas[A].Units:= [A];
  end;
end;

procedure Link(var pModel: TExplorerModel; pFrom, pTo, pUses: Integer);
begin
  var L:= Default(TExplorerLink);
  L.FromUnit:= pFrom;
  L.ToUnit:= pTo;
  L.UsesCount:= pUses;
  L.Calls:= 1;
  pModel.Links:= pModel.Links + [L];
end;

function BoxNamed(const pMap: TExplorerMap; const pName: string): Integer;
begin
  for var B:= 0 to High(pMap.Boxes) do
    if pMap.Boxes[B].Name = pName then
      Exit(B);
  raise ETestFailure.Create('no box ' + pName);
end;

function ArrowText(const pMap: TExplorerMap; const pFrom, pTo: string): string;
const
  KINDS: array[TExplorerArrowKind] of string = ('forward', 'back', 'tangle');
begin
  Result:= '';
  for var A in pMap.Arrows do
    if (A.FromBox = BoxNamed(pMap, pFrom)) and (A.ToBox = BoxNamed(pMap, pTo)) then
      Result:= KINDS[A.Kind] + ' ' + IntToStr(A.UsesCount);
end;

{ how many areas Maps[pMap] and the maps below it show as a box or in a list }
function Reached(const pModel: TExplorerModel; pMap: Integer): Integer;
begin
  Result:= 0;
  Assert.IsTrue(Length(pModel.Maps[pMap].Boxes) <= EXPLORER_MAP_BOXES, 'boxes of map ' + pModel.Maps[pMap].Folder);
  for var B in pModel.Maps[pMap].Boxes do
    if B.OpensMap <> EXPLORER_NONE then
    begin
      Assert.AreEqual(EXPLORER_NONE, B.Area, 'a box opens one thing');
      Inc(Result, Reached(pModel, B.OpensMap));
    end
    else
      Inc(Result, Length(B.Areas));
end;

procedure TDLExplorerMapTest.LayersFollowTheUses;
begin
  var M:= ModelOf(['a', 'b', 'c']);
  Link(M, 0, 1, 2);
  Link(M, 1, 2, 5);
  Link(M, 2, 0, 0);
  LayOutMap(M);
  Assert.AreEqual(1, Integer(Length(M.Maps)));
  Assert.AreEqual(2, M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'a')].Layer);
  Assert.AreEqual(1, M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'b')].Layer);
  Assert.AreEqual(0, M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'c')].Layer);
  Assert.AreEqual('forward 2', ArrowText(M.Maps[0], 'a', 'b'));
  Assert.AreEqual('', ArrowText(M.Maps[0], 'c', 'a'), 'calls without a uses entry');
end;

procedure TDLExplorerMapTest.BackArrowAndTangle;
begin
  var M:= ModelOf(['a', 'b', 'x', 'y', 'z']);
  Link(M, 0, 1, 1);
  Link(M, 1, 0, 4);
  Link(M, 2, 3, 1);
  Link(M, 3, 4, 1);
  Link(M, 4, 2, 1);
  LayOutMap(M);
  Assert.AreEqual('back 1', ArrowText(M.Maps[0], 'a', 'b'));
  Assert.AreEqual('forward 4', ArrowText(M.Maps[0], 'b', 'a'));
  Assert.AreEqual('tangle 1', ArrowText(M.Maps[0], 'x', 'y'));
  Assert.AreEqual(M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'x')].Layer, M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'z')].Layer);
end;

function Folders(const pTop: string; pCount: Integer): TArray<string>;
begin
  Result:= [];
  for var I:= 1 to pCount do
    Result:= Result + [Format('%s%.2d', [pTop, I])];
end;

procedure TDLExplorerMapTest.GroupsAboveForty;
begin
  var M:= ModelOf(Folders('p/', 20) + Folders('q/', 20));
  LayOutMap(M);
  Assert.AreEqual(1, Integer(Length(M.Maps)), '40 areas: one map');
  Assert.AreEqual(40, Integer(Length(M.Maps[0].Boxes)));
  M:= ModelOf(Folders('p/', 20) + Folders('q/', 20) + ['r']);
  LayOutMap(M);
  Assert.AreEqual(3, Integer(Length(M.Maps[0].Boxes)), '41 areas: p, q and r');
  Assert.AreEqual(41, Reached(M, 0));
  Assert.AreEqual('p', M.Maps[M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'p')].OpensMap].Folder);
end;

procedure TDLExplorerMapTest.FlatProjectListsTheRest;
begin
  var M:= ModelOf(Folders('.#', 41));
  LayOutMap(M);
  Assert.AreEqual(1, Integer(Length(M.Maps)));
  Assert.AreEqual(40, Integer(Length(M.Maps[0].Boxes)));
  Assert.AreEqual(2, Integer(Length(M.Maps[0].Boxes[BoxNamed(M.Maps[0], 'other areas (2)')].Areas)));
  Assert.AreEqual(41, Reached(M, 0));
end;

procedure TDLExplorerMapTest.DeepFoldersReachEveryArea;
begin
  var M:= ModelOf(Folders('s/', 41) + Folders('s#', 45) + Folders('.#', 3));
  LayOutMap(M);
  Assert.AreEqual(89, Reached(M, 0));
  Assert.AreEqual('s,top folder', M.Maps[0].Boxes[0].Name + ',' + M.Maps[0].Boxes[1].Name);
  Assert.AreEqual('s (own units)', M.Maps[M.Maps[0].Boxes[0].OpensMap].Boxes[0].Name);
end;

procedure TDLExplorerMapTest.FolderArrowsAddUp;
begin
  var M:= ModelOf(Folders('p/', 21) + Folders('q/', 21));
  Link(M, 0, 21, 2);
  Link(M, 1, 22, 3);
  Link(M, 0, 1, 1);
  LayOutMap(M);
  Assert.AreEqual('forward 5', ArrowText(M.Maps[0], 'p', 'q'));
  Assert.AreEqual(1, Integer(Length(M.Maps[0].Arrows)), 'links inside a folder are no arrow');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerMapTest);

end.
