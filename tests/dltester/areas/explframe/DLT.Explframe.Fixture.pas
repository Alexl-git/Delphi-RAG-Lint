unit DLT.Explframe.Fixture;

/// <summary>What the explorer areas share: the small project tests\fixtures\explorer and a model made by hand.</summary>
/// <remarks>The project has a login form that is created before the main window but has fewer events, a README, a class with a
/// generated comment only, two ordinary header comments, a markup text in a comment, two tables statements and three
/// constructors named Create in units that do not use each other.</remarks>

interface

uses
  DLT.T4e7.Common,
  DRagLint.Explorer.Types;

type
  /// <summary>Set-up help of the explorer areas.</summary>
  TExplorerFixture = class
  public
    /// <summary>Copies the shop project to the folder src of the scratch folder and indexes it.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">Index file; its base name is the project name on the page.</param>
    /// <exception cref="ETestFailure">The index run failed.</exception>
    class procedure IndexShop(pFx: TT4e7Fx; const pDb: string);
    /// <summary>Indexes the copied project again, for example after a change.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">Index file.</param>
    /// <exception cref="ETestFailure">The index run failed.</exception>
    class procedure Reindex(pFx: TT4e7Fx; const pDb: string);
    /// <summary>A finished model with six units in three areas: every field has a value, texts hold markup and a full path.</summary>
    /// <returns>The model; change a copy freely.</returns>
    class function SampleModel: TExplorerModel;
  end;

implementation

uses
  DUnitX.TestFramework;

const
  SAMPLE_ROOT = 'C:\Work\Sample\';

class procedure TExplorerFixture.Reindex(pFx: TT4e7Fx; const pDb: string);
begin
  var Res:= pFx.IndexProj(pFx.P('src\Shop.dpr'), pDb, ['--library-db', 'none']);
  Assert.AreEqual(0, Res.Code, 'index of the shop project: ' + Res.Out);
end;

class procedure TExplorerFixture.IndexShop(pFx: TT4e7Fx; const pDb: string);
begin
  pFx.CopyFixture('tests\fixtures\explorer', 'src');
  Reindex(pFx, pDb);
end;

function MakeSummary(pKind: TExplorerSummaryKind; const pText, pSource: string): TExplorerSummary;
begin
  Result.Kind:= pKind;
  Result.Text:= pText;
  Result.Source:= pSource;
end;

function MakeUnit(const pName, pRelDir: string; pArea, pUsers: Integer): TExplorerUnit;
begin
  Result:= Default(TExplorerUnit);
  Result.Name:= pName;
  Result.RelPath:= pRelDir + pName + '.pas';
  Result.Path:= SAMPLE_ROOT + Result.RelPath.Replace('/', '\');
  Result.Line:= 1;
  Result.Area:= pArea;
  Result.Users:= pUsers;
end;

function MakeClass(const pName: string; pLine, pMembers: Integer; const pText: string): TExplorerClass;
begin
  Result.Name:= pName;
  Result.Kind:= 'class';
  Result.Line:= pLine;
  Result.Members:= pMembers;
  Result.Summary:= MakeSummary((if pText = '' then eskNone else eskDoc), pText, '');
end;

function MakeLink(pFrom, pTo, pCalls, pLine: Integer): TExplorerLink;
begin
  Result.FromUnit:= pFrom;
  Result.ToUnit:= pTo;
  Result.UsesCount:= 1;
  Result.Calls:= pCalls;
  Result.FirstLine:= pLine;
end;

function MakeArea(const pId: string; const pUnits: TArray<Integer>): TExplorerArea;
begin
  Result.Id:= pId;
  Result.Name:= pId;
  Result.Folder:= pId;
  Result.Rule:= 'Folder ' + pId + '.';
  Result.Units:= pUnits;
end;

function MakeBox(pArea, pLayer: Integer; const pName: string): TExplorerBox;
begin
  Result.Name:= pName;
  Result.Area:= pArea;
  Result.OpensMap:= EXPLORER_NONE;
  Result.Areas:= [pArea];
  Result.Layer:= pLayer;
  Result.Order:= 0;
end;

function MakeArrow(pFrom, pTo, pUses: Integer; pKind: TExplorerArrowKind): TExplorerArrow;
begin
  Result.FromBox:= pFrom;
  Result.ToBox:= pTo;
  Result.UsesCount:= pUses;
  Result.Kind:= pKind;
end;

function MakeFacts: TExplorerFacts;
begin
  Result:= Default(TExplorerFacts);
  Result.ReadmeFile:= 'README.md';
  Result.ReadmeTitle:= 'Sample';
  Result.ReadmeText:= 'A sample with <b>markup</b>, see C:\Work\notes.txt.';
  Result.ProgramUnit:= 2;
  Result.FormCount:= 2;
  SetLength(Result.CreatedForms, 2);
  Result.CreatedForms[0].Name:= 'TLogin';
  Result.CreatedForms[0].UnitIndex:= 4;
  Result.CreatedForms[0].WiredEvents:= 1;
  Result.CreatedForms[1].Name:= 'TMainWindow';
  Result.CreatedForms[1].UnitIndex:= 5;
  Result.CreatedForms[1].WiredEvents:= 3;
  SetLength(Result.Tables, 1);
  Result.Tables[0].Name:= 'STOCK';
  Result.Tables[0].Routines:= 2;
  Result.Tables[0].Units:= [2, 0];
  SetLength(Result.Routines, 1);
  Result.Routines[0].Name:= 'Book.TBook.Add';
  Result.Routines[0].UnitIndex:= 0;
  Result.Routines[0].Line:= 40;
  Result.Routines[0].DecisionPoints:= 7;
end;

{ units 0..5 = core/Book, core/Price, Sample (program), data/Store, ui/Login, ui/MainWindow }
class function TExplorerFixture.SampleModel: TExplorerModel;
begin
  Result:= Default(TExplorerModel);
  Result.Project:= 'Sample';
  Result.Root:= SAMPLE_ROOT;
  Result.Fingerprint:= 'sample-1';
  Result.LeftOut:= 4;
  Result.Units:= [MakeUnit('Book', 'core/', 1, 2), MakeUnit('Price', 'core/', 1, 1), MakeUnit('Store', 'data/', 1, 1),
    MakeUnit('Sample', '', 0, 0), MakeUnit('Login', 'ui/', 2, 1), MakeUnit('MainWindow', 'ui/', 2, 1)];
  Result.Units[0].Summary:= MakeSummary(eskDoc, 'Keeps <script>alert(1)</script> orders & more.', '');
  Result.Units[0].Classes:= [MakeClass('TBook', 10, 5, 'One order book.'), MakeClass('TBookLine', 30, 2, '')];
  Result.Units[1].Summary:= MakeSummary(eskHeader, 'Prices, first kept in C:\Work\prices.txt.', '');
  Result.Units[2].Classes:= [MakeClass('TStore', 8, 3, 'Reads the tables.')];
  Result.Units[2].Summary:= MakeSummary(eskClass, 'Reads the tables.', 'TStore');
  Result.Units[3].RelPath:= 'Sample.dpr';
  Result.Units[3].Path:= SAMPLE_ROOT + 'Sample.dpr';
  Result.Units[4].Classes:= [MakeClass('TLogin', 9, 2, '')];
  Result.Units[5].Classes:= [MakeClass('TMainWindow', 9, 6, 'The main window.')];
  Result.Links:= [MakeLink(0, 1, 3, 5), MakeLink(0, 2, 14, 5), MakeLink(2, 0, 0, 7), MakeLink(3, 4, 0, 4), MakeLink(3, 5, 0, 5),
    MakeLink(5, 0, 2, 6)];
  Result.Facts:= MakeFacts;
  Result.Facts.ProgramUnit:= 3;
  Result.Areas:= [MakeArea('.', [3]), MakeArea('core', [0, 1, 2]), MakeArea('ui', [4, 5])];
  SetLength(Result.Maps, 1);
  Result.Maps[0].Folder:= '.';
  Result.Maps[0].Boxes:= [MakeBox(0, 2, '.'), MakeBox(1, 0, 'core'), MakeBox(2, 1, 'ui')];
  Result.Maps[0].Arrows:= [MakeArrow(0, 2, 2, eakForward), MakeArrow(2, 1, 1, eakForward)];
  SetLength(Result.Tour, 1);
  Result.Tour[0].Kind:= 'start';
  Result.Tour[0].Title:= 'Where it starts';
  Result.Tour[0].Why:= 'The program file creates 2 forms.';
  SetLength(Result.Tour[0].Links, 1);
  Result.Tour[0].Links[0].Text:= 'Sample';
  Result.Tour[0].Links[0].Target:= extUnit;
  Result.Tour[0].Links[0].Index:= 3;
  Result.Tour[0].Facts:= ['2 forms'];
end;

end.