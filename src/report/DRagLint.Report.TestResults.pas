unit DRagLint.Report.TestResults;

{ drag-lint 2.1 -- lane N19: the reader of test-result files (NUnit 2 / DUnitX, NUnit 3, JUnit XML) into ONE model.
  Pure: XML text in, records out. No database, no file, no clock. The `import-tests` verb (a later lane) stores the model.

  FORMAT by the root element:  test-results = NUnit 2 (what DUnitX writes), test-run = NUnit 3,
  testsuites or testsuite = JUnit. Any other root is refused BY NAME.

  PRIVACY: machine name, user name, working folder, host name and every `environment` / `properties` / `system-out`
  element are never read, so they never reach the model. (A test's own message and stack lines are copied as they
  stand; the reader cannot know what a test wrote into them.)

  NAMES: a test is Namespace + Fixture + Method. A data-driven case ("Method(1,2)" or "Method.Case") keeps the plain
  method in Method and the rest in CaseName, so the verb can match the method and keep the cases as separate rows. }

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>The input formats the reader knows.</summary>
  TTestFormat = (tfNUnit2, tfNUnit3, tfJUnit);

  /// <summary>How one test ended. Skipped, ignored and not-executed tests are all toIgnored.</summary>
  TTestOutcome = (toPassed, toFailed, toError, toIgnored);

  /// <summary>One test case of a result file.</summary>
  /// <remarks>Plain value record. StackLines holds at most MAX_STACK_LINES trimmed, non-empty lines.</remarks>
  TTestCaseRow = record
    /// <summary>Names of the enclosing suites (assembly, namespace) joined by `/`; empty when the file has none.</summary>
    SuitePath: string;
    /// <summary>The dotted namespace (unit name) of the fixture; empty when the fixture name has no dot.</summary>
    Namespace: string;
    /// <summary>The fixture (class) name without its namespace.</summary>
    Fixture: string;
    /// <summary>The method name without arguments and without a case suffix.</summary>
    Method: string;
    /// <summary>The data-driven part ("(1,2)" or the text after `Method.`); empty for a plain test.</summary>
    CaseName: string;
    /// <summary>How the test ended.</summary>
    Outcome: TTestOutcome;
    /// <summary>Run time in seconds; 0 when the file gives none.</summary>
    Seconds: Double;
    /// <summary>Failure, error or ignore message; empty when none.</summary>
    Message: string;
    /// <summary>The first lines of the stack trace.</summary>
    StackLines: TArray<string>;
  end;

  /// <summary>The model of one result file.</summary>
  TTestImport = record
    /// <summary>Which format the file was.</summary>
    Format: TTestFormat;
    /// <summary>Every test case in file order.</summary>
    Cases: TArray<TTestCaseRow>;
  end;

const
  /// <summary>Stack lines kept per failed test.</summary>
  MAX_STACK_LINES = 5;

/// <summary>Reads the text of a test-result file into the model.</summary>
/// <param name="pXml">The whole XML text.</param>
/// <param name="pImport">Receives the model; empty when False.</param>
/// <param name="pError">Receives the reason when False: an unknown root element is named, malformed XML is described.</param>
/// <returns>True when the text was read.</returns>
/// <remarks>Pure and re-entrant. Never raises for bad input.</remarks>
function ParseTestResults(const pXml: string; out pImport: TTestImport; out pError: string): Boolean;

/// <summary>The format's name for messages: "NUnit 2", "NUnit 3" or "JUnit".</summary>
/// <param name="pFormat">The format.</param>
/// <returns>The display name.</returns>
function TestFormatName(pFormat: TTestFormat): string;

implementation

uses
  System.Classes, System.StrUtils, System.Generics.Defaults;

type
  TTrNode = class
  strict private
    FName: string;
    FAttrs: TDictionary<string, string>;
    FChildren: TObjectList<TTrNode>;
  public
    Text: string;
    constructor Create(const pName: string);
    destructor Destroy; override;
    function Attr(const pName: string): string;
    function Child(const pName: string): TTrNode;
    property Name: string read FName;
    property Attrs: TDictionary<string, string> read FAttrs;
    property Children: TObjectList<TTrNode> read FChildren;
  end;

  EMalformed = class(Exception);

  TTrParser = class
  strict private
    FText: string;
    FPos: Integer;
    procedure ParseAttrs(pNode: TTrNode; out pSelfClosing: Boolean);
    function ReadName: string;
    procedure SkipTo(const pMark: string);
    procedure SkipBlanks;
  public
    function Parse(const pText: string): TTrNode;
  end;

const
  ENTITY_HEX_PREFIX = '#x';
  ENTITY_DEC_PREFIX = '#';
  ENTITY_NAMES: array[0..4] of string = ('lt', 'gt', 'amp', 'quot', 'apos');
  ENTITY_CHARS = '<>&"''';
  XML_COMMENT_OPEN = '<!--';
  CDATA_CLOSE = ']]>';
  ROOT_NUNIT2 = 'test-results';
  ROOT_NUNIT3 = 'test-run';
  ROOT_JUNIT_SUITES = 'testsuites';
  ROOT_JUNIT_SUITE = 'testsuite';

constructor TTrNode.Create(const pName: string);
begin
  inherited Create;
  FName:= pName;
  FAttrs:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  FChildren:= TObjectList<TTrNode>.Create(True);
end;

destructor TTrNode.Destroy;
begin
  FChildren.Free;
  FAttrs.Free;
  inherited;
end;

function TTrNode.Attr(const pName: string): string;
begin
  if not FAttrs.TryGetValue(pName, Result) then
    Result:= '';
end;

function TTrNode.Child(const pName: string): TTrNode;
begin
  Result:= nil;
  for var C in FChildren do
    if SameText(C.Name, pName) then
      Exit(C);
end;

function DecodeEntities(const pText: string): string;
begin
  if not pText.Contains('&') then
    Exit(pText);
  var B:= TStringBuilder.Create;
  try
    var I:= 1;
    while I <= Length(pText) do
    begin
      var Semi:= 0;
      if pText[I] = '&' then
        Semi:= PosEx(';', pText, I);
      if Semi > 0 then
      begin
        var Ent:= Copy(pText, I + 1, Semi - I - 1);
        var Named:= IndexStr(Ent, ENTITY_NAMES);
        if Named >= 0 then
          B.Append(ENTITY_CHARS[Named + 1])
        else if StartsText(ENTITY_HEX_PREFIX, Ent) then
        begin
          var Code:= StrToIntDef('$' + Copy(Ent, Length(ENTITY_HEX_PREFIX) + 1, MaxInt), -1);
          if Code >= 0 then
            B.Append(Char(Code))
          else
            B.Append('&').Append(Ent).Append(';');
        end
        else if StartsText(ENTITY_DEC_PREFIX, Ent) then
        begin
          var Code:= StrToIntDef(Copy(Ent, Length(ENTITY_DEC_PREFIX) + 1, MaxInt), -1);
          if Code >= 0 then
            B.Append(Char(Code))
          else
            B.Append('&').Append(Ent).Append(';');
        end
        else
          B.Append('&').Append(Ent).Append(';');
        I:= Semi + 1;
      end
      else
      begin
        B.Append(pText[I]);
        Inc(I);
      end;
    end;
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

procedure TTrParser.SkipBlanks;
begin
  while (FPos <= Length(FText)) and (FText[FPos] <= ' ') do
    Inc(FPos);
end;

procedure TTrParser.SkipTo(const pMark: string);
begin
  var P:= PosEx(pMark, FText, FPos);
  if P = 0 then
    raise EMalformed.Create('unterminated ' + pMark + ' section');
  FPos:= P + Length(pMark);
end;

function TTrParser.ReadName: string;
begin
  var Start:= FPos;
  while (FPos <= Length(FText)) and (FText[FPos] > ' ') and not CharInSet(FText[FPos], ['>', '/', '=']) do
    Inc(FPos);
  Result:= Copy(FText, Start, FPos - Start);
end;

procedure TTrParser.ParseAttrs(pNode: TTrNode; out pSelfClosing: Boolean);
begin
  pSelfClosing:= False;
  while True do
  begin
    SkipBlanks;
    if FPos > Length(FText) then
      raise EMalformed.Create('unexpected end inside <' + pNode.Name + '>');
    if FText[FPos] = '>' then
    begin
      Inc(FPos);
      Exit;
    end;
    if FText[FPos] = '/' then
    begin
      pSelfClosing:= True;
      SkipTo('>');
      Exit;
    end;
    var AName:= ReadName;
    if AName = '' then
      raise EMalformed.Create('bad attribute in <' + pNode.Name + '>');
    SkipBlanks;
    if (FPos > Length(FText)) or (FText[FPos] <> '=') then
      raise EMalformed.Create('attribute ' + AName + ' has no value');
    Inc(FPos);
    SkipBlanks;
    if (FPos > Length(FText)) or not CharInSet(FText[FPos], ['"', '''']) then
      raise EMalformed.Create('attribute ' + AName + ' is not quoted');
    var Quote:= FText[FPos];
    var Close:= PosEx(Quote, FText, FPos + 1);
    if Close = 0 then
      raise EMalformed.Create('unterminated value of ' + AName);
    pNode.Attrs.AddOrSetValue(AName, DecodeEntities(Copy(FText, FPos + 1, Close - FPos - 1)));
    FPos:= Close + 1;
  end;
end;

function TTrParser.Parse(const pText: string): TTrNode;
const
  CDATA_OPEN = '<![CDATA[';
begin
  FText:= pText;
  FPos:= 1;
  var Root: TTrNode:= nil;
  var Stack:= TList<TTrNode>.Create;
  try
    try
      while FPos <= Length(FText) do
      begin
        var Lt:= PosEx('<', FText, FPos);
        if Lt = 0 then
          Break;
        if (Lt > FPos) and (Stack.Count > 0) then
          Stack.Last.Text:= Stack.Last.Text + DecodeEntities(Copy(FText, FPos, Lt - FPos));
        FPos:= Lt;
        if Copy(FText, FPos, 2) = '<?' then
          SkipTo('?>')
        else if Copy(FText, FPos, Length(XML_COMMENT_OPEN)) = XML_COMMENT_OPEN then
          SkipTo('-->')
        else if Copy(FText, FPos, Length(CDATA_OPEN)) = CDATA_OPEN then
        begin
          var Start:= FPos + Length(CDATA_OPEN);
          var Close:= PosEx(CDATA_CLOSE, FText, Start);
          if Close = 0 then
            raise EMalformed.Create('unterminated CDATA section');
          if Stack.Count > 0 then
            Stack.Last.Text:= Stack.Last.Text + Copy(FText, Start, Close - Start);
          FPos:= Close + Length(CDATA_CLOSE);
        end
        else if Copy(FText, FPos, 2) = '<!' then
          SkipTo('>')
        else if Copy(FText, FPos, 2) = '</' then
        begin
          Inc(FPos, 2);
          var CName:= ReadName;
          SkipTo('>');
          if (Stack.Count = 0) or not SameText(Stack.Last.Name, CName) then
            raise EMalformed.Create('</' + CName + '> does not close an open element');
          Stack.Delete(Stack.Count - 1);
        end
        else
        begin
          Inc(FPos);
          var Node:= TTrNode.Create(ReadName);
          var Own:= True;
          try
            if Node.Name = '' then
              raise EMalformed.Create('element without a name');
            var SelfClosing: Boolean;
            ParseAttrs(Node, SelfClosing);
            if Stack.Count > 0 then
              Stack.Last.Children.Add(Node)
            else if Root = nil then
              Root:= Node
            else
              raise EMalformed.Create('more than one root element');
            Own:= False;
            if not SelfClosing then
              Stack.Add(Node);
          finally
            if Own then
              Node.Free;
          end;
        end;
      end;
      if Root = nil then
        raise EMalformed.Create('no element found');
      if Stack.Count > 0 then
        raise EMalformed.Create('<' + Stack.Last.Name + '> is not closed');
    except
      FreeAndNil(Root);
      raise;
    end;
    Result:= Root;
  finally
    Stack.Free;
  end;
end;

function TestFormatName(pFormat: TTestFormat): string;
begin
  case pFormat of
    tfNUnit2: Result:= 'NUnit 2';
    tfNUnit3: Result:= 'NUnit 3';
  else
    Result:= 'JUnit';
  end;
end;

function ParseSeconds(const pText: string): Double;
begin
  var FS:= TFormatSettings.Invariant;
  if not TryStrToFloat(Trim(pText), Result, FS) then
    Result:= 0;
end;

function FirstLines(const pText: string): TArray<string>;
begin
  var L:= TList<string>.Create;
  try
    for var Line in pText.Split([#10]) do
    begin
      var T:= Trim(Line);
      if T <> '' then
        L.Add(T);
      if L.Count >= MAX_STACK_LINES then
        Break;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ "Method", "Method(1,2)" or "Method.Case" -> Method + CaseName. }
procedure SplitMethod(const pRest: string; var pRow: TTestCaseRow);
begin
  var Rest:= pRest;
  pRow.CaseName:= '';
  var P:= Pos('(', Rest);
  if P > 0 then
  begin
    pRow.CaseName:= Copy(Rest, P, MaxInt);
    Rest:= Copy(Rest, 1, P - 1);
  end;
  P:= Pos('.', Rest);
  if P > 0 then
  begin
    pRow.CaseName:= Copy(Rest, P + 1, MaxInt) + pRow.CaseName;
    Rest:= Copy(Rest, 1, P - 1);
  end;
  pRow.Method:= Rest;
end;

procedure SplitQualified(const pQualified: string; var pRow: TTestCaseRow);
begin
  var P:= LastDelimiter('.', pQualified);
  pRow.Namespace:= Copy(pQualified, 1, P - 1);
  pRow.Fixture:= Copy(pQualified, P + 1, MaxInt);
end;

{ The qualified fixture name and the method text of a case name that starts with the fixture's name or not. }
procedure SplitCaseName(const pFixtureName, pPath, pCaseName: string; var pRow: TTestCaseRow);
begin
  var Qualified:= pFixtureName;
  if (Qualified <> '') and not Qualified.Contains('.') and (pPath <> '') then
    Qualified:= StringReplace(pPath, '/', '.', [rfReplaceAll]) + '.' + Qualified;
  var Rest:= pCaseName;
  if (Qualified <> '') and StartsText(Qualified + '.', Rest) then
    Rest:= Copy(Rest, Length(Qualified) + 2, MaxInt)
  else if (pFixtureName <> '') and StartsText(pFixtureName + '.', Rest) then
    Rest:= Copy(Rest, Length(pFixtureName) + 2, MaxInt)
  else
  begin
    { no fixture suite: the qualified name is everything before the method, which is the last dotted part
      before any argument list }
    var ArgP:= Pos('(', Rest);
    var Head:= if ArgP > 0 then Copy(Rest, 1, ArgP - 1) else Rest;
    var Dot:= LastDelimiter('.', Head);
    if Dot > 0 then
    begin
      Qualified:= Copy(Rest, 1, Dot - 1);
      Rest:= Copy(Rest, Dot + 1, MaxInt);
    end;
  end;
  SplitQualified(Qualified, pRow);
  SplitMethod(Rest, pRow);
end;

procedure TakeFailure(pCase: TTrNode; var pRow: TTestCaseRow);
begin
  for var Tag in ['failure', 'error', 'reason', 'skipped'] do
  begin
    var N:= pCase.Child(Tag);
    if N = nil then
      Continue;
    var Msg:= N.Child('message');
    if Msg <> nil then
      pRow.Message:= Trim(Msg.Text)
    else if N.Attr('message') <> '' then
      pRow.Message:= N.Attr('message');
    var Stack:= N.Child('stack-trace');
    if Stack <> nil then
      pRow.StackLines:= FirstLines(Stack.Text)
    else if (Msg = nil) and (Trim(N.Text) <> '') and not SameText(Tag, 'reason') then
      pRow.StackLines:= FirstLines(N.Text);
    Break;
  end;
end;

function OutcomeOfNUnit(const pResult, pExecuted, pLabel: string): TTestOutcome;
begin
  if SameText(pExecuted, 'False') then
    Exit(toIgnored);
  if SameText(pResult, 'Success') or SameText(pResult, 'Passed') then
    Result:= toPassed
  else if SameText(pResult, 'Failure') or SameText(pResult, 'Failed') then
    Result:= if SameText(pLabel, 'Error') then toError else toFailed
  else if SameText(pResult, 'Error') then
    Result:= toError
  else
    Result:= toIgnored;
end;

procedure WalkNUnit2(pNode: TTrNode; const pPath, pFixture: string; var pRows: TList<TTestCaseRow>);
begin
  for var C in pNode.Children do
  begin
    if SameText(C.Name, 'test-suite') then
    begin
      var Kind:= C.Attr('type');
      if SameText(Kind, 'Fixture') or SameText(Kind, 'TestFixture') then
        WalkNUnit2(C, pPath, C.Attr('name'), pRows)
      else
        WalkNUnit2(C, if pPath = '' then C.Attr('name') else pPath + '/' + C.Attr('name'), pFixture, pRows);
    end
    else if SameText(C.Name, 'results') then
      WalkNUnit2(C, pPath, pFixture, pRows)
    else if SameText(C.Name, 'test-case') then
    begin
      var Row:= Default(TTestCaseRow);
      Row.SuitePath:= pPath;
      SplitCaseName(pFixture, pPath, C.Attr('name'), Row);
      Row.Outcome:= OutcomeOfNUnit(C.Attr('result'), C.Attr('executed'), '');
      Row.Seconds:= ParseSeconds(C.Attr('time'));
      TakeFailure(C, Row);
      pRows.Add(Row);
    end;
  end;
end;

procedure WalkNUnit3(pNode: TTrNode; const pPath: string; var pRows: TList<TTestCaseRow>);
begin
  for var C in pNode.Children do
  begin
    if SameText(C.Name, 'test-suite') then
      WalkNUnit3(C, if pPath = '' then C.Attr('name') else pPath + '/' + C.Attr('name'), pRows)
    else if SameText(C.Name, 'test-case') then
    begin
      var Row:= Default(TTestCaseRow);
      Row.SuitePath:= pPath;
      var ClsAttr:= C.Attr('classname');
      var Full:= C.Attr('fullname');
      var Rest:= Full;
      if (ClsAttr <> '') and StartsText(ClsAttr + '.', Full) then
        Rest:= Copy(Full, Length(ClsAttr) + 2, MaxInt);
      if ClsAttr <> '' then
      begin
        SplitQualified(ClsAttr, Row);
        SplitMethod(Rest, Row);
      end
      else
        SplitCaseName('', pPath, Full, Row);
      Row.Outcome:= OutcomeOfNUnit(C.Attr('result'), '', C.Attr('label'));
      if SameText(C.Attr('result'), 'Skipped') or SameText(C.Attr('label'), 'Ignored') then
        Row.Outcome:= toIgnored;
      Row.Seconds:= ParseSeconds(C.Attr('duration'));
      TakeFailure(C, Row);
      pRows.Add(Row);
    end
    else
      WalkNUnit3(C, pPath, pRows);
  end;
end;

function JoinPath(const pPath, pName: string): string;
begin
  if pName = '' then
    Result:= pPath
  else if pPath = '' then
    Result:= pName
  else
    Result:= pPath + '/' + pName;
end;

procedure WalkJUnit(pNode: TTrNode; const pPath: string; var pRows: TList<TTestCaseRow>);
begin
  for var C in pNode.Children do
  begin
    if SameText(C.Name, 'testsuite') or SameText(C.Name, 'testsuites') then
      WalkJUnit(C, JoinPath(pPath, C.Attr('name')), pRows)
    else if SameText(C.Name, 'testcase') then
    begin
      var Row:= Default(TTestCaseRow);
      Row.SuitePath:= pPath;
      SplitQualified(C.Attr('classname'), Row);
      SplitMethod(C.Attr('name'), Row);
      Row.Outcome:= toPassed;
      if C.Child('skipped') <> nil then
        Row.Outcome:= toIgnored
      else if C.Child('failure') <> nil then
        Row.Outcome:= toFailed
      else if C.Child('error') <> nil then
        Row.Outcome:= toError;
      Row.Seconds:= ParseSeconds(C.Attr('time'));
      TakeFailure(C, Row);
      pRows.Add(Row);
    end;
  end;
end;

function ParseTestResults(const pXml: string; out pImport: TTestImport; out pError: string): Boolean;
begin
  pImport:= Default(TTestImport);
  pError:= '';
  var Root: TTrNode:= nil;
  try
    var Parser:= TTrParser.Create;
    try
      try
        Root:= Parser.Parse(pXml);
      except
        on E: EMalformed do
        begin
          pError:= 'not readable XML: ' + E.Message;
          Exit(False);
        end;
      end;
    finally
      Parser.Free;
    end;
    var Rows:= TList<TTestCaseRow>.Create;
    try
      if SameText(Root.Name, ROOT_NUNIT2) then
      begin
        pImport.Format:= tfNUnit2;
        WalkNUnit2(Root, '', '', Rows);
      end
      else if SameText(Root.Name, ROOT_NUNIT3) then
      begin
        pImport.Format:= tfNUnit3;
        WalkNUnit3(Root, '', Rows);
      end
      else if SameText(Root.Name, ROOT_JUNIT_SUITES) or SameText(Root.Name, ROOT_JUNIT_SUITE) then
      begin
        pImport.Format:= tfJUnit;
        WalkJUnit(Root, '', Rows);
        { a lone <testsuite> root: its own children are walked above as if it were the wrapper }
      end
      else
      begin
        pError:= 'unknown root element <' + Root.Name + '>; expected ' + ROOT_NUNIT2 + ' (NUnit 2 / DUnitX), '
          + ROOT_NUNIT3 + ' (NUnit 3), ' + ROOT_JUNIT_SUITES + ' or ' + ROOT_JUNIT_SUITE + ' (JUnit)';
        Exit(False);
      end;
      pImport.Cases:= Rows.ToArray;
    finally
      Rows.Free;
    end;
    Result:= True;
  finally
    Root.Free;
  end;
end;

end.
