unit DRagLint.LSP.TypeFacts;

{ 2.2 LSPS01 (slice S0 of docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md): what one DelphiLSP hover
  says about a name, as a record the typefacts sidecar stores. Pure: no process, no database, no index.

  The hover reply of DelphiLSP (Delphi 13) is a MarkupContent whose value is a declaration link
  `[Unit.pas:765](file:///c%3A/.../Unit.pas#765)` followed by a fenced block holding ONE declaration line, e.g.
  `property TField.AsLargeInt: Int64`. Recorded answers: tests\dltester\areas\v220lsps01. }

interface

uses
    System.JSON
  ;

type
  /// <summary>How a site's question ended.</summary>
  /// <remarks>tfoAnswered = a declaration line was read; tfoNull = DelphiLSP answered null or an empty hover (operators,
  /// literals, code it cannot parse); tfoError = the request failed or timed out (never cached).</remarks>
  TTypeFactOutcome = (tfoAnswered, tfoNull, tfoError);

  /// <summary>One fact: what DelphiLSP said about the name at one place of one file.</summary>
  /// <remarks>Keyed by (FilePath, Line, Col); valid only while FileHash, DeclHash, SettingsHash and LspVersion still match
  /// (spec 3.3). Line and Col are 1-based like the index's refs.</remarks>
  TTypeFact = record
    /// <summary>Full path of the file the site is in.</summary>
    FilePath    : string;
    /// <summary>Content hash of that file when it was asked.</summary>
    FileHash    : string;
    /// <summary>1-based line of the site.</summary>
    Line        : Integer;
    /// <summary>1-based column of the site.</summary>
    Col         : Integer;
    /// <summary>The name at the site, as the index has it.</summary>
    Name        : string;
    /// <summary>The whole declaration line of the hover, e.g. property TField.AsLargeInt: Int64.</summary>
    Signature   : string;
    /// <summary>Declaration kind: property, function, procedure, constructor, destructor, var, const, type, field, ''.</summary>
    DeclKind    : string;
    /// <summary>The static type: a property's / variable's type, a function's result type, the type itself for `type`;
    /// '' for a procedure.</summary>
    LspTypeText : string;
    /// <summary>The owner part of the declared name (TField of TField.AsLargeInt); '' for a plain name.</summary>
    OwnerQName  : string;
    /// <summary>The member part of the declared name (AsLargeInt).</summary>
    MemberName  : string;
    /// <summary>Full path of the declaring file from the hover link (or the definition answer); '' when none.</summary>
    DeclPath    : string;
    /// <summary>1-based declaration line from the link; 0 when none.</summary>
    DeclLine    : Integer;
    /// <summary>Content hash of DeclPath when it was asked; '' when there is no DeclPath.</summary>
    DeclHash    : string;
    /// <summary>Hash of the .delphilsp.json settings the answer was given under.</summary>
    SettingsHash: string;
    /// <summary>Identity of the DelphiLSP executable that answered.</summary>
    LspVersion  : string;
    /// <summary>How the question ended.</summary>
    Outcome     : TTypeFactOutcome;
    /// <summary>For tfoError: what went wrong.</summary>
    Detail      : string;
  end;

/// <summary>The stored name of an outcome.</summary>
/// <param name="pOutcome">The outcome.</param>
/// <returns>answered, null or error.</returns>
function OutcomeName(pOutcome: TTypeFactOutcome): string;

/// <summary>The outcome of a stored name.</summary>
/// <param name="pName">answered, null or error.</param>
/// <returns>The outcome; tfoError for any other text.</returns>
function OutcomeOf(const pName: string): TTypeFactOutcome;

/// <summary>Reads a declaration line into kind, owner, member and type.</summary>
/// <param name="pSignature">One line, e.g. function TFoo.Bar(X: Integer): string.</param>
/// <param name="pFact">DeclKind, OwnerQName, MemberName and LspTypeText are set; the rest is left alone.</param>
/// <remarks>Brackets ( [ &lt; nest; a colon or equals sign inside them is not the type separator, so generic owners
/// (TList&lt;string&gt;.Add) and parameter lists stay whole. A trailing directive part (`; overload`, ` read F`) is cut.</remarks>
procedure ParseSignature(const pSignature: string; var pFact: TTypeFact);

/// <summary>Reads a textDocument/hover result into a fact.</summary>
/// <param name="pResult">The result as the client returned it; nil or TJSONNull = no hover.</param>
/// <param name="pFact">Outcome and, when answered, Signature, the ParseSignature fields, DeclPath and DeclLine are set;
/// the site fields are left alone.</param>
/// <returns>True when a declaration line was found (Outcome = tfoAnswered).</returns>
/// <remarks>Accepts MarkupContent, a MarkedString (string or {language, value}) and an array of them. Never raises.</remarks>
function ParseHoverReply(pResult: TJSONValue; var pFact: TTypeFact): Boolean;

/// <summary>Reads the first location of a textDocument/definition result into DeclPath / DeclLine.</summary>
/// <param name="pResult">Location, Location[] or LocationLink[]; nil / null = none.</param>
/// <param name="pFact">DeclPath and DeclLine are set when a location is found.</param>
/// <returns>True when a location was found.</returns>
function ParseDefinitionReply(pResult: TJSONValue; var pFact: TTypeFact): Boolean;

/// <summary>A content hash of a text (SHA-1, lower-case hex).</summary>
/// <param name="pText">The text; hashed as UTF-8.</param>
/// <returns>40 hex digits.</returns>
function TextHash(const pText: string): string;

/// <summary>A content hash of a file's bytes (SHA-1, lower-case hex).</summary>
/// <param name="pPath">The file.</param>
/// <returns>40 hex digits; '' when the file cannot be read.</returns>
function FileContentHash(const pPath: string): string;

implementation

uses
    System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , System.Hash
  , System.IOUtils
  , DRagLint.LSP.VerifyClient
  ;

const
  OUTCOME_NAMES: array[TTypeFactOutcome] of string = ('answered', 'null', 'error');
  FENCE = '```';
  KINDS: array[0..9] of string = ('class function', 'class procedure', 'class property', 'property', 'function',
    'procedure', 'constructor', 'destructor', 'var', 'const');
  KIND_TYPE = 'type';
  KIND_FIELD = 'field';

function OutcomeName(pOutcome: TTypeFactOutcome): string;
begin
  Result:= OUTCOME_NAMES[pOutcome];
end;

function OutcomeOf(const pName: string): TTypeFactOutcome;
begin
  for var O: TTypeFactOutcome:= Low(TTypeFactOutcome) to High(TTypeFactOutcome) do
    if SameText(OUTCOME_NAMES[O], pName) then Exit(O);
  Result:= tfoError;
end;

{ Position of the first pStop character at bracket depth 0 at or after pFrom; 0 when none. }
function TopLevelPos(const pText: string; const pStops: TSysCharSet; pFrom: Integer): Integer;
var
  Depth: Integer;
begin
  Depth:= 0;
  for var i: Integer:= pFrom to Length(pText) do
  begin
    if (Depth = 0) and CharInSet(pText[i], pStops) then Exit(i);
    if CharInSet(pText[i], ['(', '[', '<']) then Inc(Depth)
    else if CharInSet(pText[i], [')', ']', '>']) and (Depth > 0) then Dec(Depth);
  end;
  Result:= 0;
end;

{ The last '.' at bracket depth 0; 0 when none. }
function LastTopLevelDot(const pText: string): Integer;
var
  Depth: Integer;
begin
  Result:= 0;
  Depth:= 0;
  for var i: Integer:= 1 to Length(pText) do
    if CharInSet(pText[i], ['(', '[', '<']) then Inc(Depth)
    else if CharInSet(pText[i], [')', ']', '>']) and (Depth > 0) then Dec(Depth)
    else if (Depth = 0) and (pText[i] = '.') then Result:= i;
end;

{ Cuts a directive tail: '; overload', ' read FX', ' write FX', ' default'. }
function CutDirectives(const pType: string): string;
begin
  Result:= pType;
  var Semi: Integer:= TopLevelPos(Result, [';'], 1);
  if Semi > 0 then Result:= Copy(Result, 1, Semi - 1);
  for var Word in [' read ', ' write ', ' default ', ' stored ', ' index '] do
  begin
    var P: Integer:= Pos(Word, Result + ' ');
    if P > 0 then Result:= Copy(Result, 1, P - 1);
  end;
  Result:= Trim(Result);
end;

procedure ParseSignature(const pSignature: string; var pFact: TTypeFact);
var
  Rest: string;
  Head: string;
  Stop: Integer;
  Dot : Integer;
begin
  pFact.DeclKind:= '';
  pFact.LspTypeText:= '';
  pFact.OwnerQName:= '';
  pFact.MemberName:= '';
  Rest:= Trim(pSignature);
  for var K in KINDS do
    if Rest.StartsWith(K + ' ', True) then
    begin
      pFact.DeclKind:= K;
      Rest:= Trim(Copy(Rest, Length(K) + 2, MaxInt));
      Break;
    end;
  if (pFact.DeclKind = '') and Rest.StartsWith(KIND_TYPE + ' ', True) then
  begin
    pFact.DeclKind:= KIND_TYPE;
    Rest:= Trim(Copy(Rest, Length(KIND_TYPE) + 2, MaxInt));
  end;
  if (pFact.DeclKind = '') and Rest.StartsWith(KIND_FIELD + ' ', True) then
  begin
    pFact.DeclKind:= KIND_FIELD;
    Rest:= Trim(Copy(Rest, Length(KIND_FIELD) + 2, MaxInt));
  end;
  Stop:= TopLevelPos(Rest, ['(', '[', ':', '=', ';', ' '], 1);
  { the name ends at its parameter list, its colon or its equals sign; a blank inside the name does not occur }
  Head:= if Stop > 0 then Trim(Copy(Rest, 1, Stop - 1)) else Rest;
  Dot:= LastTopLevelDot(Head);
  if Dot > 0 then
  begin
    pFact.OwnerQName:= Copy(Head, 1, Dot - 1);
    pFact.MemberName:= Copy(Head, Dot + 1, MaxInt);
  end
  else
    pFact.MemberName:= Head;
  if SameText(pFact.DeclKind, KIND_TYPE) then
  begin
    pFact.LspTypeText:= Head;
    Exit;
  end;
  if Stop = 0 then Exit;
  { skip a parameter list (functions, indexed properties) at top level }
  var After: Integer:= Stop;
  if CharInSet(Rest[After], ['(', '[']) then
    After:= TopLevelPos(Rest, [':', ';', '='], After)   { the bracket itself opens depth 1 }
  else if Rest[After] = ' ' then
    After:= TopLevelPos(Rest, [':', '='], After);
  if (After > 0) and (Rest[After] = ':') then
    pFact.LspTypeText:= CutDirectives(Copy(Rest, After + 1, MaxInt));
end;

{ The text of one MarkedString / MarkupContent / string value; '' for anything else. }
function ContentText(pValue: TJSONValue): string;
begin
  Result:= '';
  if pValue is TJSONString then Exit(TJSONString(pValue).Value);
  if pValue is TJSONObject then TJSONObject(pValue).TryGetValue<string>('value', Result);
end;

{ The first non-empty line inside the first fenced block; else the first non-empty line that is not the link. }
function DeclarationLine(const pText: string): string;
var
  Lines  : TArray<string>;
  InFence: Boolean;
  Plain  : string;
begin
  Result:= '';
  Plain:= '';
  InFence:= False;
  Lines:= pText.Replace(#13, '').Split([#10]);
  for var L in Lines do
  begin
    var T: string:= Trim(L);
    if T.StartsWith(FENCE) then
    begin
      if InFence then Break;
      InFence:= True;
      Continue;
    end;
    if T = '' then Continue;
    if InFence then Exit(T);
    if (Plain = '') and not T.StartsWith('[') then Plain:= T;
  end;
  Result:= Plain;
end;

{ Reads the first markdown link [x](file:///...#N) into path and line. }
procedure ReadLink(const pText: string; var pFact: TTypeFact);
begin
  var Open: Integer:= Pos('](file:', pText);
  if Open = 0 then Exit;
  var Close: Integer:= Pos(')', pText, Open + 2);
  if Close = 0 then Exit;
  var Uri: string:= Copy(pText, Open + 2, Close - Open - 2);
  var Hash: Integer:= LastDelimiter('#', Uri);
  pFact.DeclLine:= 0;
  if Hash > 0 then
  begin
    pFact.DeclLine:= StrToIntDef(Copy(Uri, Hash + 1, MaxInt), 0);
    Uri:= Copy(Uri, 1, Hash - 1);
  end;
  pFact.DeclPath:= UriToPath(Uri);
end;

function ParseHoverReply(pResult: TJSONValue; var pFact: TTypeFact): Boolean;
var
  Contents: TJSONValue;
  Text    : string;
begin
  Result:= False;
  pFact.Outcome:= tfoNull;
  pFact.Signature:= '';
  pFact.DeclPath:= '';
  pFact.DeclLine:= 0;
  if pResult is not TJSONObject then Exit;
  Contents:= TJSONObject(pResult).GetValue('contents');
  Text:= '';
  if Contents is TJSONArray then
  begin
    for var Item in TJSONArray(Contents) do Text:= Text + ContentText(Item) + #10;
  end
  else
    Text:= ContentText(Contents);
  var Decl: string:= DeclarationLine(Text);
  if Decl = '' then Exit;
  pFact.Signature:= Decl;
  ParseSignature(Decl, pFact);
  ReadLink(Text, pFact);
  pFact.Outcome:= tfoAnswered;
  Result:= True;
end;

function ParseDefinitionReply(pResult: TJSONValue; var pFact: TTypeFact): Boolean;
var
  Loc : TJSONValue;
  Uri : string;
  Line: Integer;
begin
  Result:= False;
  Loc:= pResult;
  if Loc is TJSONArray then
  begin
    if TJSONArray(Loc).Count = 0 then Exit;
    Loc:= TJSONArray(Loc).Items[0];
  end;
  if Loc is not TJSONObject then Exit;
  if not (TJSONObject(Loc).TryGetValue<string>('uri', Uri) or TJSONObject(Loc).TryGetValue<string>('targetUri', Uri)) then Exit;
  if not (TJSONObject(Loc).TryGetValue<Integer>('range.start.line', Line)
    or TJSONObject(Loc).TryGetValue<Integer>('targetSelectionRange.start.line', Line)) then Line:= -1;
  pFact.DeclPath:= UriToPath(Uri);
  pFact.DeclLine:= Line + 1;
  Result:= True;
end;

function TextHash(const pText: string): string;
begin
  Result:= THashSHA1.GetHashString(pText).ToLower;
end;

function FileContentHash(const pPath: string): string;
begin
  try
    Result:= THashSHA1.GetHashStringFromFile(pPath).ToLower;
  except
    on Exception do Result:= '';   { unreadable or gone: the caller treats '' as "no match" }
  end;
end;

end.
