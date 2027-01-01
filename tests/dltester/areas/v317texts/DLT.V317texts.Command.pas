unit DLT.V317texts.Command;

/// <summary>2.17 TRANSA317: `export-texts` on the small project tests\fixtures\v317texts: a form that inherits from another one, a frame
/// put on it twice, lists, collections of three makers, a query, a connection.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v317texts. The table is read back with a reader of its own.</remarks>

interface

uses
  System.Generics.Collections, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>The command as a user calls it.</summary>
  [TestFixture]
  [Category('v317texts')]
  TDLV317TextsTest = class
  strict private
    FWork: string;
    FRows: TObjectDictionary<string, TDictionary<string, string>>; { by key; each row by column }
    FKeys: TList<string>;
    function P(const pName: string): string;
    function Run(const pMore: TArray<string>; pExitCode: Integer = 0): TDLRunResult;
    procedure Read(const pMore: TArray<string> = nil; pExitCode: Integer = 0);
    procedure ReadTable(const pText: string; pSeparator: Char = ',');
    function Cell(const pKey, pColumn: string): string;
    procedure Same(const pKey, pText: string; const pNoText: string = '');
    procedure ChangeForm(const pUnit, pOld, pNew: string);
    procedure MakeRepository;
  public
    /// <summary>A fresh copy of the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Each text of a form once, with its place and line; #nnn, quotes and line ends decoded.</summary>
    [Test] procedure TextsOfForms;
    /// <summary>The number of rows is the number of strings in the forms: nothing twice, nothing missing.</summary>
    [Test] procedure EveryStringOnce;
    /// <summary>A name may have letters outside of ASCII; a plain word is no name.</summary>
    [Test] procedure Names;
    /// <summary>The texts in the code stand in the same table: a resourcestring, a message, a statement of SQL.</summary>
    [Test] procedure TextsOfCode;
    /// <summary>A form and a frame on a form list only what they write themselves, and the text says whom it replaces and who shows it.</summary>
    [Test] procedure InheritedFormsAndFrames;
    /// <summary>Lines of lists and items of collections; an item is named by its field.</summary>
    [Test] procedure ListsAndItems;
    /// <summary>What is no text for the user is there with a reason, and --skip-marked leaves it out.</summary>
    [Test] procedure MarkedNotHidden;
    /// <summary>A password is not in the table.</summary>
    [Test] procedure NoPassword;
    /// <summary>A key stays when other texts, items and controls come before it; the hash changes with its own text only.</summary>
    [Test] procedure KeysStay;
    /// <summary>A binary form gives what the same text form gives, but for the lines.</summary>
    [Test] procedure BinaryForm;
    /// <summary>Labels, long labels, captions of grids and values, messages, with the longest length.</summary>
    [Test] procedure Repository;
    /// <summary>A repository of schema 1 has fewer columns: what it has is read.</summary>
    [Test] procedure OldRepository;
    /// <summary>UTF-8 with its mark, quotes, a formula guarded, other separators.</summary>
    [Test] procedure TableForExcel;
    /// <summary>A form that cannot be read costs its own texts: it is named and the exit code is 2.</summary>
    [Test] procedure DamagedForm;
    /// <summary>The items of a tree view are stored in binary: the list is named with its line, and the exit code is 2.</summary>
    [Test] procedure BinaryList;
    /// <summary>No file of the project changes and none is added.</summary>
    [Test] procedure NothingIsWritten;
    /// <summary>Wrong arguments are refused with the reason.</summary>
    [Test] procedure Refusals;
  end;

  /// <summary>The tests on a text alone.</summary>
  [TestFixture]
  [Category('v317texts')]
  TDLV317TextRulesTest = class
  public
    /// <summary>Sentences and words are texts; addresses, SQL, numbers and GUIDs are not.</summary>
    [Test] procedure ReasonsByText;
    /// <summary>The name of the property is judged before the text; a property nobody knows holds a text unless it looks like a name.</summary>
    [Test] procedure ReasonsByProperty;
    /// <summary>The kind of line end does not count, one letter does.</summary>
    [Test] procedure HashOfAText;
    /// <summary>Keys of the three origins.</summary>
    [Test] procedure Keys;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Hash, FireDAC.Comp.Client, DLT.Paths, DLT.WorkDir, DRagLint.FieldRepo.Schema,
  DRagLint.Report.Texts, DRagLint.Report.TextsForm;

const
  FIXTURE = 'tests\fixtures\v317texts';
  TABLE_FILE = 'texts.csv';
  REPO_FILE = 'shop.dlrepo';
  MAIN = 'form:uTextMain/';

{ ---------- helpers ---------- }

function TDLV317TextsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV317TextsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v317texts');
  TDirectory.CreateDirectory(P('src'));
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
    TFile.Copy(FileName, TPath.Combine(P('src'), ExtractFileName(FileName)), True);
  FRows:= TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  FKeys:= TList<string>.Create;
end;

procedure TDLV317TextsTest.TearDown;
begin
  FreeAndNil(FKeys);
  FreeAndNil(FRows);
  TDLWorkDir.Drop(FWork);
end;

function TDLV317TextsTest.Run(const pMore: TArray<string>; pExitCode: Integer): TDLRunResult;
var
  Args: TArray<string>;
begin
  Args:= ['export-texts'];
  Args:= Args + pMore;
  Result:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(pExitCode, Result.ExitCode, string.Join(' ', Args) + ': ' + Result.StdErr);
end;

{ RFC 4180: cells between separators, quoted ones with doubled quotes and line ends. }
procedure TDLV317TextsTest.ReadTable(const pText: string; pSeparator: Char);
begin
  FRows.Clear;
  FKeys.Clear;
  var Names: TArray<string>:= nil;
  var Cells: TArray<string>:= nil;
  var One: string:= '';
  var Quoted: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(pText) do
  begin
    var Ch: Char:= pText[I];
    if Quoted then
    begin
      if Ch <> '"' then One:= One + Ch
      else if Copy(pText, I + 1, 1) = '"' then
      begin
        One:= One + Ch;
        Inc(I);
      end
      else Quoted:= False;
    end
    else if Ch = '"' then Quoted:= True
    else if (Ch = pSeparator) or (Ch = #13) then
    begin
      Cells:= Cells + [One];
      One:= '';
    end
    else if Ch <> #10 then One:= One + Ch
    else if Names = nil then
    begin
      Names:= Cells;
      Cells:= nil;
    end
    else
    begin
      Assert.AreEqual(Length(Names), Length(Cells), 'cells of ' + Cells[0]);
      var Row: TDictionary<string, string>:= TDictionary<string, string>.Create;
      for var C: Integer:= 0 to High(Names) do Row.Add(Names[C], Cells[C]);
      Assert.IsFalse(FRows.ContainsKey(Cells[0]), 'twice: ' + Cells[0]);
      FRows.Add(Cells[0], Row);
      FKeys.Add(Cells[0]);
      Cells:= nil;
    end;
    Inc(I);
  end;
  Assert.AreEqual('', One, 'the last line has no end');
end;

procedure TDLV317TextsTest.Read(const pMore: TArray<string>; pExitCode: Integer);
var
  Args: TArray<string>;
begin
  Args:= ['--project', P('src\Texts.dpr'), '--output', P(TABLE_FILE)];
  Run(Args + pMore, pExitCode);
  ReadTable(TFile.ReadAllText(P(TABLE_FILE), TEncoding.UTF8));
end;

function TDLV317TextsTest.Cell(const pKey, pColumn: string): string;
begin
  if not FRows.ContainsKey(pKey) then
    Assert.Fail('no row ' + pKey + '; there are:' + sLineBreak + string.Join(sLineBreak, FKeys.ToArray));
  Result:= FRows[pKey][pColumn];
end;

procedure TDLV317TextsTest.Same(const pKey, pText, pNoText: string);
begin
  Assert.AreEqual(pText, Cell(pKey, 'text'), pKey);
  Assert.AreEqual(pNoText, Cell(pKey, 'no_user_text'), pKey);
end;

procedure TDLV317TextsTest.ChangeForm(const pUnit, pOld, pNew: string);
begin
  var FileName: string:= P('src\' + pUnit + '.dfm');
  var Text: string:= TFile.ReadAllText(FileName, TEncoding.ASCII);
  Assert.Contains(Text, pOld);
  TFile.WriteAllText(FileName, Text.Replace(pOld, pNew, []), TEncoding.ASCII);
end;

{ ---------- forms ---------- }

procedure TDLV317TextsTest.TextsOfForms;
begin
  Read;
  Same(MAIN + '(form)/Caption', 'Orders of today');
  Same(MAIN + 'lblPrice/Caption', 'Price in '#$20AC', don''t round'#13#10'second line');
  Assert.AreEqual('TTextMainForm > pnlTop > lblPrice: TLabel', Cell(MAIN + 'lblPrice/Caption', 'place'));
  Assert.AreEqual('uTextMain.dfm', Cell(MAIN + 'lblPrice/Caption', 'file'));
  Assert.AreEqual('12', Cell(MAIN + 'lblPrice/Caption', 'line'));
  Assert.AreEqual('Caption', Cell(MAIN + 'lblPrice/Caption', 'property'));
  Assert.AreEqual('form', Cell(MAIN + 'lblPrice/Caption', 'kind'));
  Same('form:uTextBase/btnOk/Hint', 'Closes the window');
  Same(MAIN + 'colPrice/Caption', 'Unit price');
  Same(MAIN + 'colPrice/Properties.NullText', 'no price');
  Same(MAIN + 'qryOrdersQTY/DisplayLabel', 'Pieces');
  Same(MAIN + 'dlgOpen/Filter', 'Text files|*.txt');
end;

procedure TDLV317TextsTest.EveryStringOnce;
begin
  Read;
  { counted by hand in the three form files; the SQL and the parameters are one row each }
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var Key: string in FKeys do
    begin
      var Name: string:= Key.Substring(0, Key.IndexOf('/'));
      var Count: Integer:= 0;
      Counts.TryGetValue(Name, Count);
      Counts.AddOrSetValue(Name, Count + 1);
    end;
    Assert.AreEqual(5, Counts['form:uTextBase'], 'uTextBase');
    Assert.AreEqual(2, Counts['form:uTextFrame'], 'uTextFrame');
    Assert.AreEqual(30, Counts['form:uTextMain'], 'uTextMain' + sLineBreak + string.Join(sLineBreak, FKeys.ToArray));
    Assert.AreEqual(1, Counts['res:uTextMain'], 'resourcestrings');
    Assert.AreEqual(2, Counts['code:uTextMain'], 'literals');
    Assert.AreEqual(3, Counts['code:Texts'], 'the files the program names');
    Assert.AreEqual(6, Integer(Counts.Count));
  finally
    Counts.Free;
  end;
end;

procedure TDLV317TextsTest.Names;
begin
  Assert.IsTrue(LooksLikeName('PART_NO'));
  Assert.IsTrue(LooksLikeName('Gr'#246#223'e_1'), 'a name with letters outside of ASCII');
  Assert.IsFalse(LooksLikeName('Gr'#246#223'e'), 'a word');
  Assert.IsFalse(LooksLikeName('Part number'));
end;

procedure TDLV317TextsTest.TextsOfCode;
const
  CLICK = 'code:uTextMain/TTextMainForm.btnOkClick/#';
begin
  Read;
  Same('res:uTextMain/SNoOrder', 'There is no order');
  Assert.AreEqual('resourcestring', Cell('res:uTextMain/SNoOrder', 'kind'));
  Same(CLICK + TextHash('The order was saved'), 'The order was saved');
  Assert.AreEqual('literal', Cell(CLICK + TextHash('The order was saved'), 'kind'));
  Assert.AreEqual('uTextMain.pas', Cell(CLICK + TextHash('The order was saved'), 'file'));
  Same(CLICK + TextHash('SELECT PRICE FROM ORDERS'), 'SELECT PRICE FROM ORDERS', 'SQL');
end;

procedure TDLV317TextsTest.InheritedFormsAndFrames;
begin
  Read;
  Same('form:uTextBase/btnOk/Caption', '&OK');
  Assert.AreEqual('', Cell('form:uTextBase/btnOk/Caption', 'note'), 'the heir has a caption of its own');
  Assert.AreEqual('also shown by TTextMainForm', Cell('form:uTextBase/btnOk/Hint', 'note'));
  Assert.AreEqual('also shown by TTextMainForm', Cell('form:uTextBase/btnCancel/Caption', 'note'));
  Same(MAIN + 'btnOk/Caption', '&Save');
  Assert.AreEqual('replaces "&OK" of uTextBase', Cell(MAIN + 'btnOk/Caption', 'note'));
  Same(MAIN + 'fraShip.lblStreet/Caption', 'Ship to street');
  Assert.AreEqual('replaces "Street" of uTextFrame', Cell(MAIN + 'fraShip.lblStreet/Caption', 'note'));
  Assert.AreEqual('TTextMainForm > fraShip > lblStreet: TLabel', Cell(MAIN + 'fraShip.lblStreet/Caption', 'place'));
  Assert.IsFalse(FRows.ContainsKey(MAIN + 'fraBill.lblStreet/Caption'), 'the frame lists it');
  Assert.AreEqual('also shown by TTextMainForm', Cell('form:uTextFrame/lblCity/Caption', 'note'));
end;

procedure TDLV317TextsTest.ListsAndItems;
begin
  Read;
  var List: string:= MAIN + 'cbColour/Items.Strings#';
  Same(List + TextHash('Red'), 'Red');
  Same(List + TextHash('Red') + '~2', 'Red');
  Assert.AreEqual('1', Cell(List + TextHash('Red'), 'item'));
  Assert.AreEqual('3', Cell(List + TextHash('Red') + '~2', 'item'));
  Same(List + TextHash('Gr'#$FC'n'), 'Gr'#$FC'n');
  Assert.AreEqual('form-list', Cell(List + TextHash('Red'), 'kind'));
  Same(MAIN + 'grdOrders/Columns[FieldName=QTY].Title.Caption', 'Quantity');
  Assert.AreEqual('1', Cell(MAIN + 'grdOrders/Columns[FieldName=QTY].Title.Caption', 'item'));
  Same(MAIN + 'colPrice/Properties.Items[Value=C].Description', 'Cheap');
  Same(MAIN + 'sbStatus/Panels[].Text#' + TextHash('Offline'), 'Offline');
  Assert.AreEqual('2', Cell(MAIN + 'sbStatus/Panels[].Text#' + TextHash('Offline'), 'item'));
end;

procedure TDLV317TextsTest.MarkedNotHidden;
begin
  Read;
  Same(MAIN + 'Label1/Caption', 'Label1', 'name of the component');
  Same(MAIN + 'pnlTop/Caption', 'pnlTop', 'name of the component');
  Same(MAIN + 'cbColour/Items.Strings#' + TextHash('12'), '''12', 'no letters');
  Same(MAIN + 'colPrice/DataBinding.FieldName', 'PRICE', 'name in the database');
  Same(MAIN + 'colPrice/PropertiesClassName', 'TcxImageComboBoxProperties', 'setting');
  Same(MAIN + 'grdOrders/TitleFont.Name', 'Segoe UI', 'font');
  Same(MAIN + 'colPrice/Properties.Items[Value=C].Value', 'C', 'stored value');
  Same(MAIN + 'qryOrders/SQL.Strings', 'SELECT QTY'#13#10'FROM ORDERS', 'SQL');
  Same(MAIN + 'qryOrdersQTY/DisplayFormat', '0 pcs', 'format');
  var All: Integer:= FKeys.Count;
  Read(['--skip-marked']);
  Assert.IsTrue(FKeys.Count < All);
  Assert.IsTrue(FKeys.Count > 0);
  for var Key: string in FKeys do Assert.AreEqual('', Cell(Key, 'no_user_text'), Key);
end;

procedure TDLV317TextsTest.NoPassword;
begin
  Read;
  Same(MAIN + 'conMain/Params.Strings', '<masked>', 'setting');
  Assert.DoesNotContain(TFile.ReadAllText(P(TABLE_FILE), TEncoding.UTF8), 'masterkey');
end;

procedure TDLV317TextsTest.KeysStay;
begin
  Read;
  var Before: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var Key: string in FKeys do Before.Add(Key, Cell(Key, 'text_hash'));
    ChangeForm('uTextMain', '        ''Red''', '        ''Blue'''#13#10'        ''Red''');
    ChangeForm('uTextMain', '    Columns = <', '    Columns = <'#13#10'      item'#13#10'        FieldName = ''NEW'''#13#10'        Title.Caption = ''New'''#13#10'      end');
    ChangeForm('uTextMain', '    Panels = <', '    Panels = <'#13#10'      item'#13#10'        Text = ''First'''#13#10'      end');
    ChangeForm('uTextMain', '  object pnlTop: TPanel', '  object btnNew: TButton'#13#10'    Caption = ''Neu'''#13#10'  end'#13#10'  object pnlTop: TPanel');
    ChangeForm('uTextMain', '''Orders of today''', '''Orders of this week''');
    Read;
    for var Pair in Before do
      if Pair.Key <> MAIN + '(form)/Caption' then
        Assert.AreEqual(Pair.Value, Cell(Pair.Key, 'text_hash'), Pair.Key)
      else
        Assert.AreNotEqual(Pair.Value, Cell(Pair.Key, 'text_hash'));
    Assert.AreEqual(Integer(Before.Count) + 5, Integer(FKeys.Count), 'Blue, NEW, New, First, Neu');
    Assert.AreEqual('3', Cell(MAIN + 'sbStatus/Panels[].Text#' + TextHash('Offline'), 'item'));
  finally
    Before.Free;
  end;
end;

procedure TDLV317TextsTest.BinaryForm;
begin
  Read;
  var Before: TArray<string>:= FKeys.ToArray;
  var Source: TBytesStream:= TBytesStream.Create(TFile.ReadAllBytes(P('src\uTextMain.dfm')));
  var Target: TMemoryStream:= TMemoryStream.Create;
  try
    ObjectTextToResource(Source, Target);
    Target.SaveToFile(P('src\uTextMain.dfm'));
  finally
    Target.Free;
    Source.Free;
  end;
  Read;
  Assert.AreEqual(string.Join(sLineBreak, Before), string.Join(sLineBreak, FKeys.ToArray));
  Same(MAIN + 'lblPrice/Caption', 'Price in '#$20AC', don''t round'#13#10'second line');
end;

{ ---------- the repository ---------- }

procedure TDLV317TextsTest.MakeRepository;
begin
  CreateRepository(P(REPO_FILE));
  var Repo: TFDConnection:= OpenRepository(P(REPO_FILE), False);
  try
    Repo.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME, DISPLAY_LABEL, LONG_LABEL, DB_DESCRIPTION) ' +
      'VALUES (''ORDERS'', ''QTY'', ''Quantity'', ''Quantity that was ordered'', ''set by the import'')');
    Repo.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME, DISPLAY_LABEL) VALUES (''ORDERS'', ''ORDER_NO'', ''ORDER_NO'')');
    Repo.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME) VALUES (''ORDERS'', ''EMPTY'')');
    Repo.ExecSQL('INSERT INTO DL_GRID_COLUMNS (FORM_NAME, VIEW_NAME, COLUMN_NAME, COLUMN_INDEX, CAPTION) VALUES (''OrdersForm'', ''tvOrders'', ''colQty'', 0, ''Pieces'')');
    Repo.ExecSQL('INSERT INTO DL_GRID_CONTAINERS (FORM_NAME, VIEW_NAME, CONTAINER_NAME, CONTAINER_KIND, CONTAINER_INDEX, CAPTION) ' +
      'VALUES (''OrdersForm'', ''tvOrders'', ''Band1'', ''band'', 0, ''Amounts'')');
    Repo.ExecSQL('INSERT INTO DL_ENUMVALUES (ENUMTYPE, EORDER, NAME, ESTRING, CAPTION) VALUES (''TState'', 0, ''osOpen'', ''Open'', ''Not yet shipped'')');
    Repo.ExecSQL('INSERT INTO DL_ERROR_MESSAGES (CONSTRAINT_NAME, MESSAGE_STRING, CONSTR_TYPE) VALUES (''UQ_ORDERS'', ''This order exists'', ''UNIQUE'')');
  finally
    Repo.Free;
  end;
end;

procedure TDLV317TextsTest.Repository;
begin
  MakeRepository;
  Read;
  var Forms: Integer:= FKeys.Count;
  Read(['--repo', P(REPO_FILE)]);
  Assert.AreEqual(Forms + 9, Integer(FKeys.Count));
  Same('repo:field/ORDERS.QTY/DISPLAY_LABEL', 'Quantity');
  Assert.AreEqual('40', Cell('repo:field/ORDERS.QTY/DISPLAY_LABEL', 'max_length'));
  Assert.AreEqual('ORDERS.QTY', Cell('repo:field/ORDERS.QTY/DISPLAY_LABEL', 'place'));
  Assert.AreEqual('repo-field', Cell('repo:field/ORDERS.QTY/DISPLAY_LABEL', 'kind'));
  Assert.AreEqual('', Cell('repo:field/ORDERS.QTY/DISPLAY_LABEL', 'line'));
  Same('repo:field/ORDERS.QTY/LONG_LABEL', 'Quantity that was ordered');
  Same('repo:field/ORDERS.QTY/DB_DESCRIPTION', 'set by the import', 'description for developers');
  Same('repo:field/ORDERS.ORDER_NO/DISPLAY_LABEL', 'ORDER_NO', 'name of the field');
  Same('repo:grid/OrdersForm.tvOrders.colQty/CAPTION', 'Pieces');
  Same('repo:band/OrdersForm.tvOrders.Band1/CAPTION', 'Amounts');
  Same('repo:value/TState.osOpen/ESTRING', 'Open');
  Same('repo:value/TState.osOpen/CAPTION', 'Not yet shipped');
  Same('repo:message/UQ_ORDERS/MESSAGE_STRING', 'This order exists');
end;

procedure TDLV317TextsTest.OldRepository;
begin
  CreateRepository(P(REPO_FILE), 1);
  var Repo: TFDConnection:= OpenRepository(P(REPO_FILE), False);
  try
    Repo.ExecSQL('INSERT INTO DL_FIELDS_INFO (TABLE_NAME, FIELD_NAME, DISPLAY_LABEL) VALUES (''ORDERS'', ''QTY'', ''Quantity'')');
  finally
    Repo.Free;
  end;
  Read(['--repo', P(REPO_FILE)]);
  Same('repo:field/ORDERS.QTY/DISPLAY_LABEL', 'Quantity');
end;

{ ---------- the table ---------- }

procedure TDLV317TextsTest.TableForExcel;
begin
  Read;
  var Bytes: TBytes:= TFile.ReadAllBytes(P(TABLE_FILE));
  Assert.IsTrue((Bytes[0] = $EF) and (Bytes[1] = $BB) and (Bytes[2] = $BF), 'byte order mark');
  Same(MAIN + 'grdOrders/Columns[FieldName=PRICE].Title.Caption', '''=Price');
  Assert.AreEqual(TextHash('=Price'), Cell(MAIN + 'grdOrders/Columns[FieldName=PRICE].Title.Caption', 'text_hash'), 'of the text without the guard');
  var Keys: string:= string.Join('|', FKeys.ToArray);
  Read(['--separator', 'comma']);
  Assert.AreEqual(Keys, string.Join('|', FKeys.ToArray));
  Run(['--project', P('src\Texts.dpr'), '--output', P(TABLE_FILE), '--separator', 'semicolon']);
  ReadTable(TFile.ReadAllText(P(TABLE_FILE), TEncoding.UTF8), ';');
  Assert.AreEqual(Keys, string.Join('|', FKeys.ToArray));
  var Count: Integer:= FKeys.Count;
  ReadTable(Run(['--root', P('src'), '--separator', 'tab']).StdOut, #9);
  Assert.AreEqual(Count, Integer(FKeys.Count), 'a folder gives what the project gives');
  for var Key: string in FKeys do Assert.Contains('|' + Keys + '|', '|' + Key + '|');
end;

procedure TDLV317TextsTest.DamagedForm;
begin
  TFile.WriteAllText(P('src\uTextBase.dfm'), 'this is no form', TEncoding.ASCII);
  Read(nil, 2);
  Same(MAIN + 'btnOk/Caption', '&Save');
  Assert.IsFalse(FRows.ContainsKey('form:uTextBase/btnOk/Caption'));
  Assert.Contains(Run(['--project', P('src\Texts.dpr')], 2).StdErr, 'uTextBase.dfm');
end;

procedure TDLV317TextsTest.BinaryList;
begin
  ChangeForm('uTextMain', '  object dlgOpen: TOpenDialog', '  object tvParts: TTreeView'#13#10'    Items.NodeData = {'#13#10'      0301000000}'#13#10'  end'#13#10'  object dlgOpen: TOpenDialog');
  Read(nil, 2);
  Same(MAIN + 'dlgOpen/Filter', 'Text files|*.txt');
  Assert.Contains(Run(['--project', P('src\Texts.dpr')], 2).StdErr, 'tvParts: TTreeView');
end;

procedure TDLV317TextsTest.NothingIsWritten;

  function Picture: string;
  begin
    var Lines: TStringList:= TStringList.Create;
    try
      Lines.Sorted:= True;
      for var FileName: string in TDirectory.GetFiles(FWork, '*', TSearchOption.soAllDirectories) do
        if not FileName.EndsWith(TABLE_FILE) then Lines.Add(FileName + ' ' + THashSHA2.GetHashStringFromFile(FileName));
      Result:= Lines.Text;
    finally
      Lines.Free;
    end;
  end;

begin
  MakeRepository;
  var Before: string:= Picture;
  Read(['--repo', P(REPO_FILE)]);
  Assert.AreEqual(Before, Picture);
end;

procedure TDLV317TextsTest.Refusals;
begin
  Assert.Contains(Run([], 2).StdErr, 'give --project');
  Assert.Contains(Run(['--project', P('src\Texts.dpr'), '--root', P('src')], 2).StdErr, 'one of them');
  Assert.Contains(Run(['--project', P('src\No.dpr')], 2).StdErr, 'not found');
  Assert.Contains(Run(['--root', P('src'), '--repo', P('no.dlrepo')], 2).StdErr, 'repository not found');
  Assert.Contains(Run(['--root', P('src'), '--separator', 'pipe'], 2).StdErr, 'comma, semicolon or tab');
  Assert.Contains(Run(['--root', P('src'), '--output', P('src\uTextMain.dfm')], 2).StdErr, 'names a file of the project');
  Assert.IsTrue(TFile.ReadAllText(P('src\uTextMain.dfm')).StartsWith('inherited'), 'the form is untouched');
  Assert.Contains(Run(['--root', P('src'), '--nonsense'], 3).StdErr, 'export-texts');
end;

{ ---------- the text alone ---------- }

procedure TDLV317TextRulesTest.ReasonsByText;
begin
  for var Text: string in ['Save', 'Select a customer from the list', 'See www.example.com for more', 'Update the set of prices', 'Order no.', '&File', 'OK',
    'Enter your password: '] do
    Assert.AreEqual('', NoTextReason(Text), Text);
  Assert.AreEqual('no letters', NoTextReason('12.50 %'));
  Assert.AreEqual('GUID', NoTextReason('{6E2B7E0E-3B0C-4C2B-9C2D-7A4B51D0A317}'));
  Assert.AreEqual('SQL', NoTextReason('select id from orders'));
  Assert.AreEqual('SQL', NoTextReason('DELETE FROM ORDERS WHERE ID = 1'));
  Assert.AreEqual('file or address', NoTextReason('C:\Data\x'));
  Assert.AreEqual('file or address', NoTextReason('https://example.com'));
  Assert.AreEqual('file or address', NoTextReason('orders.csv'));
  Assert.AreEqual('registry key', NoTextReason('Software\Acme\Shop'));
  Assert.AreEqual('connection', NoTextReason('User=SYSDBA;Password=x'));
  Assert.IsTrue(LooksLikeName('cxGrid1'));
  Assert.IsTrue(LooksLikeName('ORDER_NO'));
  Assert.IsFalse(LooksLikeName('Save'));
  Assert.IsFalse(LooksLikeName('SAVE'));
  Assert.IsFalse(LooksLikeName('Save as'));
end;

procedure TDLV317TextRulesTest.ReasonsByProperty;
begin
  Assert.AreEqual('', FormNoText('Save', 'Caption', 'Save'));
  Assert.AreEqual('', FormNoText('edState', 'Properties.NullText', 'N/A'));
  Assert.AreEqual('', FormNoText('btnA', 'AlternateCaption', 'Order2'), 'every caption is one, whatever it looks like');
  Assert.AreEqual('', FormNoText('gridA', 'SomethingNew', 'Drop a column here'));
  Assert.AreEqual('looks like a name', FormNoText('gridA', 'SomethingNew', 'TBlueSkin'));
  Assert.AreEqual('font', FormNoText('lblA', 'Style.Font.Name', 'Arial'));
  Assert.AreEqual('name in the database', FormNoText('edA', 'DataBinding.DataField', 'Name'));
  Assert.AreEqual('filter of a data set', FormNoText('qryA', 'Filter', 'STATE = 1'));
  Assert.AreEqual('password or connection', FormNoText('conA', 'Password', 'x'));
end;

procedure TDLV317TextRulesTest.HashOfAText;
begin
  Assert.AreEqual(TextHash('a'#13#10'b'), TextHash('a'#10'b'));
  Assert.AreEqual(TextHash('a'#13#10'b'), TextHash('a'#13'b'));
  Assert.AreNotEqual(TextHash('Save'), TextHash('save'));
  Assert.AreEqual('hba7816bf8f01', TextHash('abc'), 'the known SHA-256 of abc');
end;

procedure TDLV317TextRulesTest.Keys;
begin
  Assert.AreEqual('form:uMain/(form)/Caption', FormTextKey('uMain', '', 'Caption'));
  Assert.AreEqual('repo:field/ORDERS.QTY/DISPLAY_LABEL', RepoTextKey('field', 'ORDERS.QTY', 'DISPLAY_LABEL'));
  Assert.AreEqual('res:uTexts/SNoOrder', CodeTextKey(tkResourceString, 'uTexts', 'SNoOrder', 'No order'));
  Assert.AreEqual('const:uTexts/TITLE', CodeTextKey(tkConst, 'uTexts', 'TITLE', 'x'));
  Assert.AreEqual('code:uMain/(unit)/#' + TextHash('x'), CodeTextKey(tkLiteral, 'uMain', '', 'x'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV317TextsTest);
  TDUnitX.RegisterTestFixture(TDLV317TextRulesTest);

end.
