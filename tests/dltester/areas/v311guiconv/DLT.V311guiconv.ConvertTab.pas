unit DLT.V311guiconv.ConvertTab;

/// <summary>The tab Convert of the rule editor: its rule books, its source units, its button and its result grid.</summary>
/// <remarks>Its controls are found by their place beside each other, as the drivers did. The record holds windows of the editor and owns nothing.</remarks>

interface

uses
  Winapi.Windows,
  DLT.V311guiconv.Editor;

type
  /// <summary>The controls of the tab and what a user does with them.</summary>
  TConvertTab = record
  strict private
    FEd: TGuiEditor;
    procedure Locate;
  public
    /// <summary>The button Add...</summary>
    AddButton: HWND;
    /// <summary>The list of rule books.</summary>
    Books: HWND;
    /// <summary>The button Check all.</summary>
    CheckAllButton: HWND;
    /// <summary>The button Convert.</summary>
    ConvertButton: HWND;
    /// <summary>The button Delete of the source units.</summary>
    DeleteButton: HWND;
    /// <summary>The grid of results.</summary>
    Grid: HWND;
    /// <summary>The list of source units.</summary>
    Sources: HWND;
    /// <summary>Chooses Conversion > Convert... and finds the controls.</summary>
    /// <param name="pEd">The editor.</param>
    /// <returns>The tab.</returns>
    class function Open(pEd: TGuiEditor): TConvertTab; static;
    /// <summary>Whether every control was found.</summary>
    /// <returns>True when none is missing.</returns>
    function Found: Boolean;
    /// <summary>The controls for a failure message.</summary>
    /// <returns>One handle each.</returns>
    function Text: string;
    /// <summary>Checks all rule books.</summary>
    procedure CheckAll;
    /// <summary>Adds a unit through the button and the file dialog.</summary>
    /// <param name="pPath">The unit.</param>
    /// <returns>'' = it is in the list, else what was missing.</returns>
    function Add(const pPath: string): string;
    /// <summary>Adds a file and leaves the questions that follow to the caller.</summary>
    /// <param name="pPath">Full path, or several in quotes.</param>
    /// <returns>'' = the dialog took it; else what went wrong.</returns>
    function Pick(const pPath: string): string;
    /// <summary>Adds a file and answers the question that follows.</summary>
    /// <param name="pPath">Full path, or several in quotes.</param>
    /// <param name="pButton">Caption of the button.</param>
    /// <returns>'' = added and answered; else what went wrong.</returns>
    function PickAnswer(const pPath, pButton: string): string;
    /// <summary>Takes every unit off the list.</summary>
    procedure Clear;
    /// <summary>A further button of the tab.</summary>
    /// <param name="pCaption">Its caption.</param>
    /// <returns>The button; 0 = none.</returns>
    function Extra(const pCaption: string): HWND;
    /// <summary>The files on the list, in order, without their folders.</summary>
    /// <returns>Names joined by commas.</returns>
    function Listed: string;
    /// <summary>The row of a book in the list of books.</summary>
    /// <param name="pName">File name.</param>
    /// <returns>The state of its box as TGuiWin.CheckState tells it; -2 = not listed.</returns>
    function BookState(const pName: string): Integer;
    /// <summary>Selects the first source unit and presses Delete.</summary>
    procedure DeleteFirst;
    /// <summary>Whether a status line is one of a running conversion.</summary>
    /// <param name="pLine">The line.</param>
    /// <returns>True while it runs.</returns>
    class function InProgress(const pLine: string): Boolean; static;
    /// <summary>Waits for the line that ends a conversion, or for a question.</summary>
    /// <param name="pBefore">The line before the click.</param>
    /// <returns>The status line.</returns>
    function Outcome(const pBefore: string): string;
    /// <summary>Presses Convert and waits for the outcome.</summary>
    /// <returns>The status line.</returns>
    function Run: string;
  end;

const
  /// <summary>A form whose code sets three members of a label; a static text has only one of them.</summary>
  WORK_PAS = 'unit FixUnit;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;'#13#10#13#10'type'#13#10'  TFixForm = class(TForm)'#13#10 +
    '    Label1: TLabel;'#13#10'    procedure FormCreate(Sender: TObject);'#13#10'  end;'#13#10#13#10'var'#13#10'  FixForm: TFixForm;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10 +
    'procedure TFixForm.FormCreate(Sender: TObject);'#13#10'begin'#13#10'  Label1.Caption:= ''Hi'';'#13#10'  Label1.Layout:= tlCenter;'#13#10'  Label1.WordWrap:= True;'#13#10'end;'#13#10#13#10'end.'#13#10;
  /// <summary>The rule book for it.</summary>
  WORK_BOOK = '#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls'#13#10'#link Caption <- Caption'#13#10'#link Left <- Left'#13#10'#link Top <- Top'#13#10;

/// <summary>Shows the work list and waits for its status line.</summary>
/// <param name="pEd">The editor.</param>
/// <returns>The status line.</returns>
function ShowWorkList(pEd: TGuiEditor): string;

/// <summary>The list of kinds of rows on the tab Work list: the check list with "unmapped".</summary>
/// <param name="pEd">The editor.</param>
/// <returns>The list; 0 = none.</returns>
function WorkFilter(pEd: TGuiEditor): HWND;

/// <summary>The grid on the tab Work list.</summary>
/// <param name="pEd">The editor.</param>
/// <returns>The list view; 0 = none.</returns>
function WorkGrid(pEd: TGuiEditor): HWND;

/// <summary>One column of a list view on one line.</summary>
/// <param name="pList">The list view.</param>
/// <param name="pColumn">0 = the first.</param>
/// <returns>The texts, joined by commas.</returns>
function JoinedColumn(pList: HWND; pColumn: Integer): string;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Winapi.Messages,
  DLT.V311guiconv.Win;

function ShowWorkList(pEd: TGuiEditor): string;
begin
  pEd.Menu('View|Work list');
  Result:= pEd.WaitStatus('^Work list: ', ABSENT_SEC * 10);
end;

function WorkFilter(pEd: TGuiEditor): HWND;
begin
  for var H: HWND in TGuiWin.Find(pEd.Main, 'TCheckListBox') do
    if MatchText('unmapped', TGuiWin.ListTexts(H)) then Exit(H);
  Result:= 0;
end;

function WorkGrid(pEd: TGuiEditor): HWND;
begin
  { in the same panel as the filter }
  var Filter: HWND:= WorkFilter(pEd);
  Result:= if Filter = 0 then 0 else TGuiWin.First(TGuiWin.Find(GetParent(GetParent(Filter)), 'TListView'));
end;

function JoinedColumn(pList: HWND; pColumn: Integer): string;
begin
  Result:= string.Join(',', TGuiWin.Column(pList, pColumn));
end;

class function TConvertTab.Open(pEd: TGuiEditor): TConvertTab;
begin
  Result:= Default(TConvertTab);
  Result.FEd:= pEd;
  pEd.Menu('Conversion|Convert...');
  var Tab: TConvertTab:= Result;
  pEd.Wait(STEP_SEC,
    function: Boolean
    begin
      Tab.Locate;
      Result:= Tab.Found;
    end);
  pEd.Idle;
  Result:= Tab;
end;

procedure TConvertTab.Locate;
begin
  { the button that has a progress bar beside it: the menu word is on other buttons too }
  ConvertButton:= 0;
  for var B: HWND in TGuiWin.FindShown(FEd.Main, 'TButton', 'Convert') do
    if Length(TGuiWin.Find(GetParent(B), 'TProgressBar')) = 1 then ConvertButton:= B;
  if ConvertButton = 0 then Exit;
  var Middle: HWND:= GetParent(GetParent(ConvertButton));
  var Page: HWND:= GetParent(Middle);
  Grid:= TGuiWin.First(TGuiWin.Find(Middle, 'TListView'));
  CheckAllButton:= TGuiWin.First(TGuiWin.Find(Page, 'TButton', 'Check all'));
  AddButton:= TGuiWin.First(TGuiWin.Find(Page, 'TButton', 'Add...'));
  if (CheckAllButton = 0) or (AddButton = 0) then Exit;
  Books:= TGuiWin.First(TGuiWin.Find(GetParent(GetParent(CheckAllButton)), 'TCheckListBox'));
  DeleteButton:= TGuiWin.First(TGuiWin.Find(GetParent(AddButton), 'TButton', 'Delete'));
  Sources:= TGuiWin.First(TGuiWin.Find(GetParent(GetParent(AddButton)), 'TListBox'));
end;

function TConvertTab.Found: Boolean;
begin
  Result:= (Grid <> 0) and (CheckAllButton <> 0) and (Books <> 0) and (AddButton <> 0) and (DeleteButton <> 0) and (Sources <> 0);
end;

function TConvertTab.Text: string;
begin
  Result:= Format('grid=%x check all=%x books=%x add=%x delete=%x sources=%x', [Grid, CheckAllButton, Books, AddButton, DeleteButton, Sources]);
end;

procedure TConvertTab.CheckAll;
begin
  TGuiWin.Click(CheckAllButton);
  FEd.Idle;
end;

function TConvertTab.Add(const pPath: string): string;
begin
  TGuiWin.Click(AddButton);
  Result:= FEd.OpenFrom(pPath);
  FEd.Idle;
  if (Result = '') and not MatchText(pPath, TGuiWin.ListTexts(Sources)) then Result:= 'not in the list: ' + string.Join(' | ', TGuiWin.ListTexts(Sources));
end;

function TConvertTab.Pick(const pPath: string): string;
begin
  TGuiWin.Click(AddButton);
  Result:= FEd.OpenFrom(pPath);
end;

function TConvertTab.PickAnswer(const pPath, pButton: string): string;
begin
  Result:= Pick(pPath);
  if Result = '' then Result:= FEd.Answer(pButton);
  FEd.Idle;
end;

procedure TConvertTab.Clear;
begin
  SendMessage(Sources, LB_SETSEL, 1, -1);
  TGuiWin.Click(DeleteButton);
  FEd.Idle;
end;

function TConvertTab.Extra(const pCaption: string): HWND;
begin
  Result:= TGuiWin.First(TGuiWin.Find(GetParent(GetParent(GetParent(ConvertButton))), 'TButton', pCaption));
end;

function TConvertTab.Listed: string;
begin
  var Names: TArray<string>:= TGuiWin.ListTexts(Sources);
  for var I: Integer:= 0 to High(Names) do Names[I]:= ExtractFileName(Names[I]);
  Result:= string.Join(',', Names);
end;

function TConvertTab.BookState(const pName: string): Integer;
begin
  Result:= -2;
  var Names: TArray<string>:= TGuiWin.ListTexts(Books);
  for var I: Integer:= 0 to High(Names) do
    if Names[I].StartsWith(pName) then Result:= TGuiWin.CheckState(Books, I);
end;
procedure TConvertTab.DeleteFirst;
begin
  SendMessage(Sources, LB_SETSEL, 1, 0);
  TGuiWin.Click(DeleteButton);
  FEd.Idle;
end;

class function TConvertTab.InProgress(const pLine: string): Boolean;
begin
  Result:= pLine.StartsWith('Converting ') or pLine.StartsWith('Unit ') or pLine.StartsWith('Book ') or pLine.StartsWith('All ') or pLine.StartsWith('Final reindex (total ');
end;

function TConvertTab.Outcome(const pBefore: string): string;
begin
  var Ed: TGuiEditor:= FEd;
  Ed.Wait(SLOW_SEC,
    function: Boolean
    begin
      var Line: string:= Ed.Status;
      Result:= (Ed.WaitCls(CLS_MESSAGE, 0) <> 0) or (Ed.WaitCls(CLS_DIALOG, 0) <> 0) or ((Line <> pBefore) and (Line <> '') and not InProgress(Line));
    end);
  Result:= Ed.Status;
end;

function TConvertTab.Run: string;
begin
  var Before: string:= FEd.Status;
  TGuiWin.Click(ConvertButton);
  Result:= Outcome(Before);
end;

end.