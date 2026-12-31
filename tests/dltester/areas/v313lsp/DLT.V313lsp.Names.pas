unit DLT.V313lsp.Names;

/// <summary>2.13 LSP313: F12 on a local name, the order of completion and the search for a part of a name, with a project index and a platform library.</summary>
/// <remarks>Category v313lsp. The library is an index named library-Win64.sqlite, which is how the engine knows one.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>One project, one library, one server session per question.</summary>
  [TestFixture]
  [Category('v313lsp')]
  TDLTV313lspNamesTest = class
  strict private
    FFx: TC4Fx;
    function Ask(const pMethod, pParams, pText: string): TJSONValue;
    function At(const pText, pMark, pWord: string; pBehind: Integer = 0): string;
    procedure LeadsTo(const pMark, pWord, pDeclMark: string);
    function Names(const pResult: TJSONValue): TArray<string>;
    function Found(const pQuery: string): TArray<string>;
  public
    /// <summary>Indexes the project and the library.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes both.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Each use leads to one place, the declaration of its own block.</summary>
    [TestCase('First loop', 'use1,Item,decl1')]
    [TestCase('Second loop of the same name', 'use2,Item,decl2')]
    [TestCase('Counting loop', 'use3,Item,decl3')]
    [TestCase('Variable of a block', 'use2,Extra,declExtra')]
    [TestCase('Var section', 'decl1,List,declList')]
    [TestCase('Parameter', 'useParam,Amount,declParam')]
    [TestCase('Anonymous method', 'useInner,Inner,declInner')]
    [TestCase('Exception variable', 'useErr,Err,declErr')]
    [TestCase('On the declaration', 'decl2,Item,decl2')]
    procedure Local_LeadsToItsDeclaration(const pMark, pWord, pDecl: string);
    /// <summary>The text in the editor counts, not the file on disk.</summary>
    [Test] procedure Local_InUnsavedText;
    /// <summary>A member after a dot and a name inside a `with` are not taken for the local of the same name.</summary>
    [Test] procedure Member_IsNoLocal;
    /// <summary>2.16: a member leads to the class of the value in front of it, in the project and in the library, and to nothing else of
    /// that name; the caret behind the last letter counts too.</summary>
    /// <param name="pMark">The line of the use.</param>
    /// <param name="pUnit">The unit it leads to.</param>
    /// <param name="pLine">The 0-based line there, as it is written in the file.</param>
    [TestCase('Project class', 'useMember,uOrder.pas,    Item: Integer; { declField }')]
    [TestCase('Library class', 'useLib,uLib.pas,    Item: Integer;')]
    procedure Member_LeadsToItsClass(const pMark, pUnit, pLine: string);
    /// <summary>The control: a class leads to its declaration.</summary>
    [Test] procedure Class_LeadsToItsDeclaration;
    /// <summary>Local, own class, ancestor, unit, project, library; nothing that cannot be written there (a private member is open to its unit, a strict one is not).</summary>
    [Test] procedure Completion_NearestFirst;
    /// <summary>A cut list says so, a whole one does not.</summary>
    [Test] procedure Completion_CutListSaysSo;
    /// <summary>The start, the middle and the end of a name find it; the project comes before the library.</summary>
    [Test] procedure Search_FindsPartsOfNames;
    /// <summary>A short text and a common one stay within the limit; locals are not found.</summary>
    [Test] procedure Search_Limits;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4fs1.Common;

const
  CRLF = #13#10;
  ORDER_UNIT = 'uOrder.pas';
  DEFAULTS_ENV = 'DRAGLINT_CONTEXT_DEFAULTS';
  MANY = 230; { more than one completion answer holds }
  ORDER =
    'unit uOrder;' + CRLF + 'interface' + CRLF + 'uses uBase, uLib;' + CRLF +
    'type' + CRLF +
    '  TBox = class' + CRLF + '  public' + CRLF + '    Item: Integer; { declField }' + CRLF + '    FQForeign: Integer;' + CRLF + '  private' + CRLF + '    FQInUnit: Integer;' + CRLF + '  strict private' + CRLF + '    FQHidden: Integer;' + CRLF + '  end;' + CRLF +
    '  TOrderItem = class(TBaseItem)' + CRLF + '  private' + CRLF + '    FQuantity: Integer;' + CRLF + '  public' + CRLF +
    '    function LineTotal: Integer;' + CRLF + '    procedure Walk(Amount: Integer);' + CRLF + '  end;' + CRLF +
    '  TDiscountRule = class { declRule }' + CRLF + '  end;' + CRLF +
    'var' + CRLF + '  FQUnitLevel: Integer;' + CRLF + '  GBox: TBox;' + CRLF + '  GLib: TLibBox;' + CRLF +
    'implementation' + CRLF +
    'procedure Other;' + CRLF + 'var' + CRLF + '  FQOtherLocal: Integer;' + CRLF + 'begin' + CRLF + '  FQOtherLocal := 1;' + CRLF + 'end;' + CRLF +
    'function TOrderItem.LineTotal: Integer;' + CRLF + 'var' + CRLF + '  FQZLocal: Integer;' + CRLF + 'begin' + CRLF + '  FQZLocal := 1;' + CRLF +
    '  Result := FQ; { complete }' + CRLF + '  Result := Zz; { many }' + CRLF + 'end;' + CRLF +
    'procedure TOrderItem.Walk(Amount: Integer); { declParam }' + CRLF +
    'var' + CRLF + '  List: TArray<Integer>; { declList }' + CRLF +
    'begin' + CRLF +
    '  for var Item in List do { decl1 }' + CRLF + '    Take(Item); { use1 }' + CRLF +
    '  for var Item in List do { decl2 }' + CRLF + '  begin' + CRLF +
    '    var Extra: Integer := 1; { declExtra }' + CRLF + '    Take(Extra + Item); { use2 }' + CRLF + '  end;' + CRLF +
    '  for var Item := 1 to 3 do { decl3 }' + CRLF + '  begin' + CRLF + '    Take(Item); { use3 }' + CRLF +
    '    Take(GBox.Item); { useMember }' + CRLF + '    Take(GLib.Item); { useLib }' + CRLF +
    '    with GBox do' + CRLF + '      Take(Item); { useWith }' + CRLF + '  end;' + CRLF +
    '  Take(Amount); { useParam }' + CRLF +
    '  Call(procedure(Inner: Integer) { declInner }' + CRLF + '    begin' + CRLF + '      Take(Inner); { useInner }' + CRLF + '    end);' + CRLF +
    '  try' + CRLF + '    Take(1);' + CRLF + '  except' + CRLF + '    on Err: TProblem do { declErr }' + CRLF + '      Tell(Err.Text); { useErr }' + CRLF + '  end;' + CRLF +
    '  Rule := TDiscountRule.Create; { useRule }' + CRLF +
    'end;' + CRLF + 'end.' + CRLF;
  BASE = 'unit uBase;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TBaseItem = class' + CRLF + '  protected' + CRLF + '    FQuota: Integer;' + CRLF +
    '  private' + CRLF + '    FQBaseHidden: Integer;' + CRLF + '  end;' + CRLF + 'const' + CRLF + '  FQProject = 1;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF;

function LibrarySource: string;
begin
  Result:= 'unit uLib;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TLibBox = class' + CRLF + '  protected' + CRLF + '    FQGuarded: Integer;' + CRLF + '  public' + CRLF +
    '    Item: Integer;' + CRLF + '    FQAOpen: Integer;' + CRLF + '  end;' + CRLF + '  TLibDiscountRule = class' + CRLF + '  end;' + CRLF + 'const' + CRLF + '  FQALibrary = 1;' + CRLF;
  for var I: Integer:= 1 to MANY do Result:= Result + Format('  ZzMany%.3d = %d;', [I, I]) + CRLF;
  Result:= Result + 'procedure LibRoutine(DiscountParam: Integer);' + CRLF + 'implementation' + CRLF + 'procedure LibRoutine(DiscountParam: Integer);' + CRLF +
    'begin' + CRLF + 'end;' + CRLF + 'end.' + CRLF;
end;

{ 0-based line that holds the comment. }
function LineOf(const pText, pMark: string): Integer;
begin
  var Lines: TArray<string>:= pText.Split([CRLF]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains('{ ' + pMark + ' }') then Exit(I);
  raise Exception.Create('no line ' + pMark);
end;

procedure TDLTV313lspNamesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v313lspnames');
  SetEnvironmentVariable(DEFAULTS_ENV, PChar(FFx.P('no-defaults.json')));
  FFx.Put('app\' + ORDER_UNIT, ORDER);
  FFx.Put('app\uBase.pas', BASE);
  FFx.Put('lib\uLib.pas', LibrarySource);
  Assert.AreEqual(0, TT4s1.Idx(FFx, FFx.P('app'), FFx.P('app.sqlite')), 'project index');
  Assert.AreEqual(0, TT4s1.Idx(FFx, FFx.P('lib'), FFx.P('library-Win64.sqlite')), 'library index');
end;

procedure TDLTV313lspNamesTest.TearDownFixture;
begin
  SetEnvironmentVariable(DEFAULTS_ENV, nil);
  FreeAndNil(FFx);
end;

{ The result of one request after the file was opened with pText. The caller frees it. }
function TDLTV313lspNamesTest.Ask(const pMethod, pParams, pText: string): TJSONValue;
begin
  var Open: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FFx.P('app\' + ORDER_UNIT))) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pText) + '}}';
  var Run: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, FFx.Work, FFx.P('app.sqlite'),
    [TT4fLspReq.Note('textDocument/didOpen', Open), TT4fLspReq.Req(pMethod, pParams)], ['--db', FFx.P('library-Win64.sqlite')]);
  try
    Result:= nil;
    for var Id: Integer in [T4F_LSP_ID_FIRST, T4F_LSP_ID_FIRST + 1] do
      if (Result = nil) and (Run.ResultOf(Id) <> nil) then Result:= TJSONValue(Run.ResultOf(Id).Clone);
    Assert.IsNotNull(Result, pMethod + ': no answer ' + Run.Proc.StdErr);
  finally
    Run.Free;
  end;
end;

{ Request parameters for the last pWord on the marked line, before the comment. }
function TDLTV313lspNamesTest.At(const pText, pMark, pWord: string; pBehind: Integer): string;
begin
  var Line: Integer:= LineOf(pText, pMark);
  var Code: string:= pText.Split([CRLF])[Line];
  Code:= Copy(Code, 1, Pos('{', Code) - 1);
  Result:= TT4fRpc.PosParams(TT4fRpc.FileUri(FFx.P('app\' + ORDER_UNIT)), Line, Code.LastIndexOf(pWord) + pBehind);
end;

procedure TDLTV313lspNamesTest.LeadsTo(const pMark, pWord, pDeclMark: string);
begin
  var Places: TJSONValue:= Ask('textDocument/definition', At(ORDER, pMark, pWord), ORDER);
  try
    Assert.IsTrue(Places is TJSONArray);
    Assert.AreEqual<Integer>(1, TJSONArray(Places).Count, Places.ToString);
    var Place: TJSONValue:= TJSONArray(Places).Items[0];
    Assert.AreEqual(LineOf(ORDER, pDeclMark), Place.GetValue<Integer>('range.start.line'), Place.ToString);
    Assert.EndsWith(ORDER_UNIT, Place.GetValue<string>('uri'), True);
  finally
    Places.Free;
  end;
end;

procedure TDLTV313lspNamesTest.Local_LeadsToItsDeclaration(const pMark, pWord, pDecl: string);
begin
  LeadsTo(pMark, pWord, pDecl);
end;

procedure TDLTV313lspNamesTest.Local_InUnsavedText;
begin
  var Text: string:= ORDER.Replace('implementation' + CRLF, 'implementation' + CRLF + CRLF + CRLF);
  var Places: TJSONValue:= Ask('textDocument/definition', At(Text, 'use1', 'Item'), Text);
  try
    Assert.AreEqual<Integer>(1, TJSONArray(Places).Count, Places.ToString);
    var Line: Integer:= LineOf(Text, 'decl1');
    Assert.AreEqual(Line, TJSONArray(Places).Items[0].GetValue<Integer>('range.start.line'));
    Assert.AreEqual(Text.Split([CRLF])[Line].IndexOf('Item'), TJSONArray(Places).Items[0].GetValue<Integer>('range.start.character'));
  finally
    Places.Free;
  end;
end;

procedure TDLTV313lspNamesTest.Member_LeadsToItsClass(const pMark, pUnit, pLine: string);
begin
  var Target: TArray<string>:= (if pUnit = ORDER_UNIT then ORDER else LibrarySource).Split([CRLF]);
  for var Behind: Integer in [0, Length('Item')] do
  begin
    var Places: TJSONValue:= Ask('textDocument/definition', At(ORDER, pMark, 'Item', Behind), ORDER);
    try
      Assert.AreEqual<Integer>(1, TJSONArray(Places).Count, Behind.ToString + ': ' + Places.ToString);
      Assert.EndsWith(pUnit, Places.GetValue<string>('[0].uri'), True);
      Assert.AreEqual(pLine.TrimRight, Target[Places.GetValue<Integer>('[0].range.start.line')].TrimRight, Places.ToString);
    finally
      Places.Free;
    end;
  end;
end;

procedure TDLTV313lspNamesTest.Member_IsNoLocal;
begin
  for var Mark: string in ['useMember', 'useWith'] do
  begin
    var Places: TJSONValue:= Ask('textDocument/definition', At(ORDER, Mark, 'Item'), ORDER);
    try
      var HasField: Boolean:= False;
      for var Place: TJSONValue in TJSONArray(Places) do
        HasField:= HasField or (Place.GetValue<Integer>('range.start.line') = LineOf(ORDER, 'declField'));
      Assert.IsTrue(HasField, Mark + ': ' + Places.ToString);
    finally
      Places.Free;
    end;
  end;
end;

procedure TDLTV313lspNamesTest.Class_LeadsToItsDeclaration;
begin
  LeadsTo('useRule', 'TDiscountRule', 'declRule');
end;

{ The labels as a client shows them: by sortText. }
function TDLTV313lspNamesTest.Names(const pResult: TJSONValue): TArray<string>;
begin
  Result:= nil;
  var Keys: TArray<string>:= nil;
  for var Item: TJSONValue in pResult.GetValue<TJSONArray>('items') do Keys:= Keys + [Item.GetValue<string>('sortText') + #9 + Item.GetValue<string>('label')];
  TArray.Sort<string>(Keys, TIStringComparer.Ordinal);
  for var Key: string in Keys do Result:= Result + [Key.Split([#9])[1]];
end;

procedure TDLTV313lspNamesTest.Completion_NearestFirst;
begin
  { the caret is after FQ }
  var Params: string:= At(ORDER, 'complete', ';');
  var Reply: TJSONValue:= Ask('textDocument/completion', Params, ORDER);
  try
    Assert.AreEqual('FQZLocal,FQuantity,FQuota,FQUnitLevel,FQProject,FQForeign,FQInUnit,FQALibrary,FQAOpen', string.Join(',', Names(Reply)));
  finally
    Reply.Free;
  end;
end;

procedure TDLTV313lspNamesTest.Completion_CutListSaysSo;
begin
  for var Mark: string in ['many', 'complete'] do
  begin
    var Reply: TJSONValue:= Ask('textDocument/completion', At(ORDER, Mark, ';'), ORDER);
    try
      Assert.AreEqual(Mark = 'many', Reply.GetValue<Boolean>('isIncomplete'), Mark);
      Assert.IsTrue(Length(Names(Reply)) > 0, Mark);
    finally
      Reply.Free;
    end;
  end;
end;

function TDLTV313lspNamesTest.Found(const pQuery: string): TArray<string>;
begin
  Result:= nil;
  var Reply: TJSONValue:= Ask('workspace/symbol', '{"query":' + TT4fRpc.JStr(pQuery) + '}', ORDER);
  try
    for var Item: TJSONValue in TJSONArray(Reply) do Result:= Result + [Item.GetValue<string>('name')];
  finally
    Reply.Free;
  end;
end;

procedure TDLTV313lspNamesTest.Search_FindsPartsOfNames;
begin
  for var Query: string in ['Discount', 'discountr', 'Rule'] do
    Assert.AreEqual('TDiscountRule,TLibDiscountRule', string.Join(',', Found(Query)), Query);
  Assert.AreEqual('TDiscountRule', string.Join(',', Found('TDiscount')));
  Assert.AreEqual('TDiscountRule', string.Join(',', Found('tdiscountrule')).Split([','])[0], 'the whole name first');
end;

procedure TDLTV313lspNamesTest.Search_Limits;
begin
  Assert.AreEqual<Integer>(50, Length(Found('Many')), 'a library gives 50');
  Assert.AreEqual<Integer>(50, Length(Found('Zz')), 'two letters: names that begin with them');
  Assert.AreEqual('', string.Join(',', Found('DiscountPar')), 'a parameter');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313lspNamesTest);

end.
