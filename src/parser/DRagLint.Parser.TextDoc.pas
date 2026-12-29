unit DRagLint.Parser.TextDoc;

(* 1.69 GDK-1 (INBOX-gdk-graphify-context4d idea 1): configuration files and PDF
   documents as TEXT NODES, beside the Markdown ones of DRagLint.Parser.Markdown.

   Implements IParser for .ini, .json and .pdf. Emits no symbols and no
   references -- none of these files takes part in name resolution. What it emits
   is string_literals rows:

     source 'ini'   kind 'ini-section'  a [Section] header; owner_name ''
                    kind 'ini-entry'    one key=value line, text 'key=value'
                                        (both sides trimmed); owner_name = the
                                        section ('' before the first)
     source 'json'  kind 'json-value'   one scalar value: text 'key=value' inside
                                        an object, 'value' inside an array;
                                        owner_name = the dotted path of the
                                        enclosing keys ('' at the top level)
     source 'pdf'   kind 'pdf-text'     a piece (at most PDF_NODE_CHARS) of the
                                        text shown by one content stream;
                                        owner_name 'text stream <n>'; start_line
                                        = the piece's 1-based ordinal in the file
                                        (a PDF has no lines)

   SECRETS (MASK-169): a value that may be a credential -- by the name of its key,
   section or path, by its own shape, or by a sibling that names one -- is stored as
   '<masked>' (DRagLint.Parser.SecretMask), its key is kept. The clear text never
   leaves this unit. A ; or # line of an .ini, a // or /* */ comment and malformed
   text of a .json yield nothing.

   The link to code is made at query time by DRagLint.Query.TextNodes (graph
   --format json|html). Nothing is resolved here.

   PDF reading is deliberately small: uncompressed and /FlateDecode content
   streams, literal strings shown inside BT..ET, WinAnsi bytes read as Latin-1.
   An encrypted file, hex strings (CID fonts), and streams under any other filter
   yield no text -- never garbage: a piece that is not mostly letters, digits and
   spaces is dropped. *)

interface

uses
  System.SysUtils
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Longest PDF text node; a longer stream text is cut at spaces into several.</summary>
  PDF_NODE_CHARS = 1000;

type
  /// <summary>Text-node extractor for configuration files (.ini, .json) and PDF documents (.pdf).</summary>
  /// <remarks>
  /// Stateless and thread-safe: every Parse call owns its own state. Never raises on
  /// malformed input: it keeps what it read up to the defect.
  /// </remarks>
  TTextDocParser = class(TInterfacedObject, IParser)
    public
      /// <summary>The files.language value of every file this parser takes.</summary>
      /// <returns>'text' -- a language the uses / deps readers already exclude.</returns>
      function LanguageName: string;
      /// <summary>The extensions this parser claims.</summary>
      /// <returns>['.ini', '.json', '.pdf'].</returns>
      /// <remarks>
      /// A directory walk admits none of them (see IsTextDocExt and
      /// TIndexer.WalkAndIndex); a project index admits the ones beside its project file
      /// (ExpandProjectScope).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Returns: ['.ini', '.json', '.pdf']</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.FileExtensions</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Parser.TextDoc.TTextDocParser.LanguageName"/>
      /// <seealso cref="DRagLint.Parser.TextDoc.TTextDocParser.Parse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FileExtensions: TArray<string>;
      /// <summary>Splits one .ini, .json or .pdf file into text nodes.</summary>
      /// <param name="ASource">The file bytes. .ini / .json: UTF-8 (a BOM is skipped), never
      /// pre-processed. .pdf: the RAW file bytes (see IsRawBytesDocExt).</param>
      /// <param name="AFilePath">Its extension picks the reader; any other extension gives an
      /// empty result.</param>
      /// <returns>A result whose Literals hold the nodes in file order; Symbols and References
      /// are empty.</returns>
      function Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
  end;

/// <summary>True for an extension whose files are text nodes, not code: .md and the
/// TTextDocParser extensions.</summary>
/// <param name="AExt">An extension with its dot, any case.</param>
/// <returns>True for '.md', '.ini', '.json', '.pdf'.</returns>
/// <remarks>
/// The indexer never pre-processes such a file (an {$IFDEF} in prose is text) and a
/// directory walk never admits one: only a project index does, for the files beside its
/// project file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DropExcludedDocs (DRagLint.CLI.IndexRun.pas), DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.WalkAndIndex (DRagLint.Core.Indexer.pas)</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <para>Returns: MatchText(AExt, ['.md', '.ini', '.json', '.pdf'])</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsTextDocExt(const AExt: string): Boolean;

/// <summary>True for an extension whose bytes reach the parser untranscoded.</summary>
/// <param name="AExt">An extension with its dot, any case.</param>
/// <returns>True for '.pdf' only: a binary file that UTF-8 transcoding would destroy.</returns>
function IsRawBytesDocExt(const AExt: string): Boolean;

implementation

uses
  System.Classes
  , System.Math
  , System.Character
  , System.StrUtils
  , System.ZLib
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Parser.SecretMask
  ;

const
  { A text node longer than this is cut, as in DRagLint.Parser.Markdown. }
  MAX_NODE_CHARS = 4000;
  KIND_INI_SECTION = 'ini-section';
  KIND_INI_ENTRY   = 'ini-entry'  ;
  KIND_JSON_VALUE  = 'json-value' ;
  KIND_PDF_TEXT    = 'pdf-text'   ;
  { A TJ displacement at or below this (thousandths of a text-space unit) is a word gap. }
  PDF_WORD_GAP = -200;
  { How far before 'stream' the stream dictionary is looked for. }
  PDF_DICT_WINDOW = 1024;
  { Smallest share (percent) of letters, digits and spaces a PDF piece must have to be kept. }
  PDF_MIN_TEXT_PCT = 70;
  PDF_MIN_TEXT_LEN = 3;
  PCT = 100;
  OCTAL_DIGITS = 3;
  OCTAL_BASE = 8;
  HEX_DIGITS = 4;
  BYTE_MASK = $FF;
  BYTE_CR = 13;
  BYTE_LF = 10;
  { Read size of one inflate step. }
  INFLATE_CHUNK = 65536;

{ Collapses every run of whitespace to one space and trims; caps the length. }
function Collapse(const AText: string; AMax: Integer): string;
var
  Sb   : TStringBuilder;
  Ch   : Char          ;
  Space: Boolean       ;
begin
  Sb:= TStringBuilder.Create;
  try
    Space:= False;
    for Ch in AText do
      if Ch <= ' ' then Space:= Sb.Length > 0
      else
      begin
        if Space then Sb.Append(' ');
        Space:= False;
        Sb.Append(Ch);
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
  if Length(Result) > AMax then Result:= Copy(Result, 1, AMax);
end;

{ One single-line node; its source is the kind's prefix ('ini-entry' -> 'ini'). }
procedure AddLit(ALits: TList<TStringLiteral>; const AKind, AOwner, AText: string; ALine, ACol, AEndCol: Integer);
var
  Lit: TStringLiteral;
begin
  Lit:= Default(TStringLiteral);
  Lit.Text:= Collapse(AText, MAX_NODE_CHARS);
  if Lit.Text = '' then Exit;
  Lit.Source   := Copy(AKind, 1, Pos('-', AKind) - 1);
  Lit.Kind     := AKind;
  Lit.OwnerName:= AOwner;
  Lit.StartLine:= ALine;
  Lit.StartCol := ACol;
  Lit.EndLine  := ALine;
  Lit.EndCol   := AEndCol;
  ALits.Add(Lit);
end;

function Utf8Text(const ASource: TBytes): string;
begin
  Result:= TEncoding.UTF8.GetString(ASource);
  if (Result <> '') and (Result[1] = #$FEFF) then Delete(Result, 1, 1);
end;

{ ---- .ini ---- }

type
  { What masking one group of nodes (an ini section, a json object or array) needs to know. }
  TNodeInfo = record
    Key   : string ;   { as stored; '' for an array element }
    Naming: Boolean;   { its value is the NAME of a secret: kept, and it masks its siblings }
  end;

{ One entry as read: its value may still be a secret. }
  TRawNode = record
    Kind  : string ;
    Owner : string ;
    Key   : string ;   { '' for an array element }
    Value : string ;
    Secret: Boolean;   { its section or an enclosing key names a secret }
    Line  : Integer;
    Col   : Integer;
    EndCol: Integer;
  end;

{ Masks the value of every node from AFrom on, when one of them names a secret. A name counts for its own
  group only: the group is done here, so the object around it keeps its values. }
procedure MaskSiblings(ALits: TList<TStringLiteral>; AInfo: TList<TNodeInfo>; AFrom: Integer);
begin
  var Found: Boolean:= False;
  for var K: Integer:= AFrom to AInfo.Count - 1 do
    if AInfo[K].Naming then Found:= True;
  if not Found then Exit;
  for var K: Integer:= AFrom to AInfo.Count - 1 do
  begin
    var Info: TNodeInfo:= AInfo[K];
    if not Info.Naming then
    begin
      var Lit: TStringLiteral:= ALits[K];
      Lit.Text:= if Info.Key <> '' then Info.Key + '=' + MASKED_VALUE else MASKED_VALUE;
      ALits[K]:= Lit;
    end;
    Info.Naming:= False;
    AInfo[K]:= Info;
  end;
end;

{ True for a key whose value NAMES something: "name": "DB_PASSWORD" beside "value": "..". }
function IsNamingKey(const AKey: string): Boolean;
begin
  Result:= EndsText('name', AKey) or MatchText(AKey, ['key', 'id', 'type', 'field', 'kind', 'variable', 'var', 'param',
    'parameter', 'setting', 'option', 'property', 'header', 'env', 'k', 'n', 'label', 'title']);
end;

{ A list of accounts: its keys are user names, its values their passwords. }
function IsAccountList(const AName: string): Boolean;
begin
  Result:= MatchText(AName, ['users', 'logins', 'accounts']);
end;

{ The text of one node, its value masked when it may be a secret; AInfo gets the node. }
procedure AddMasked(ALits: TList<TStringLiteral>; AInfo: TList<TNodeInfo>; AMask: TSecretMask; const ANode: TRawNode);
var
  Info : TNodeInfo;
  Value: string;
begin
  Value:= Trim(ANode.Value);
  Info.Key:= AMask.MaskKey(ANode.Key);
  Info.Naming:= ((ANode.Key = '') or IsNamingKey(ANode.Key)) and AMask.IsSecretName(Value) and not AMask.IsSecretValue(Value);
  if (Value <> '') and (ANode.Secret or (Info.Key <> ANode.Key) or AMask.IsSecretKey(ANode.Key) or AMask.IsSecretValue(Value)) then
  begin
    Value:= MASKED_VALUE;
    Info.Naming:= False;
  end;
  var Before: Integer:= ALits.Count;
  AddLit(ALits, ANode.Kind, ANode.Owner, if ANode.Key <> '' then Info.Key + '=' + Value else Value, ANode.Line, ANode.Col, ANode.EndCol);
  if ALits.Count > Before then AInfo.Add(Info);
end;

{ The entry part of one .ini line. AInPem: inside a PEM block that a previous line opened. }
procedure ParseIniEntry(const ABody: string; AMask: TSecretMask; var AInPem, APrevMasked: Boolean; out AKey, AValue: string);
var
  EqAt: Integer;
begin
  AKey:= '';
  AValue:= '';
  if AInPem then
  begin
    AInPem:= not ABody.Contains('-----END');
    Exit;
  end;
  AInPem:= ABody.Contains('-----BEGIN') and not ABody.Contains('-----END');
  { the base64 tail of a value that was wrapped onto this line }
  if EndsStr('==', ABody) and not ABody.Contains(' ') or (APrevMasked and EndsStr('=', ABody) and (Pos('=', ABody) = Length(ABody))) then Exit;
  EqAt:= Pos('=', ABody);
  if EqAt < 2 then Exit;   { no key }
  AKey  := Trim(Copy(ABody, 1, EqAt - 1));
  AValue:= Trim(Copy(ABody, EqAt + 1, MaxInt));
  APrevMasked:= AMask.IsSecretKey(AKey) or AMask.IsSecretValue(AValue);
end;

procedure ParseIni(const AText: string; ALits: TList<TStringLiteral>; AInfo: TList<TNodeInfo>; AMask: TSecretMask);
var
  Lines     : TArray<string>;
  Line      : string;
  Body      : string;
  Section   : string;
  Node      : TRawNode;
  I         : Integer;
  Col       : Integer;
  From      : Integer;
  InPem     : Boolean;
  PrevMasked: Boolean;
begin
  From:= 0;
  Node:= Default(TRawNode);
  Node.Kind:= KIND_INI_ENTRY;
  InPem:= False;
  PrevMasked:= False;
  Lines:= AText.Split([#10]);
  for I:= 0 to High(Lines) do
  begin
    Line:= Lines[I];
    if EndsStr(#13, Line) then SetLength(Line, Length(Line) - 1);
    Body:= Trim(Line);
    if (Body = '') or CharInSet(Body[1], [';', '#']) then Continue;
    Col:= Length(Line) - Length(TrimLeft(Line)) + 1;
    if not InPem and StartsStr('[', Body) and EndsStr(']', Body) then
    begin
      MaskSiblings(ALits, AInfo, From);
      Section:= Trim(Copy(Body, 2, Length(Body) - 2));
      Node.Secret:= AMask.IsSecretKey(Section) or IsAccountList(Section);
      Section:= AMask.MaskKey(Section);
      Node.Owner:= Section;
      PrevMasked:= False;
      if Section <> '' then
      begin
        AddLit(ALits, KIND_INI_SECTION, '', Section, I + 1, Col, Length(Line) + 1);
        while AInfo.Count < ALits.Count do AInfo.Add(Default(TNodeInfo));
      end;
      From:= AInfo.Count;
      Continue;
    end;
    ParseIniEntry(Body, AMask, InPem, PrevMasked, Node.Key, Node.Value);
    if Node.Key = '' then Continue;
    Node.Line  := I + 1;
    Node.Col   := Col;
    Node.EndCol:= Length(Line) + 1;
    AddMasked(ALits, AInfo, AMask, Node);
  end;
  MaskSiblings(ALits, AInfo, From);
end;

{ ---- .json ---- }

type
  TJsonFrame = record
    IsObject: Boolean;
    Key     : string ;
    Secret  : Boolean;   { every value below is a secret's }
    From    : Integer;   { the first node of the frame }
  end;

  TJsonScan = class
    Text     : string;
    Lits     : TList<TStringLiteral>;
    Info     : TList<TNodeInfo>;
    Mask     : TSecretMask;
    Stack    : TList<TJsonFrame>;
    I        : Integer;
    Line     : Integer;
    LineStart: Integer;
    ExpectKey: Boolean;
    Pending  : string;
    constructor Create(const AText: string; ALits: TList<TStringLiteral>; AInfo: TList<TNodeInfo>; AMask: TSecretMask);
    destructor Destroy; override;
    function Path: string;
    function InObject: Boolean;
    function ReadString(out AValue: string): Boolean;
    procedure Value(const AValue: string; ALine, ACol: Integer);
    procedure Open(AIsObject: Boolean);
    procedure Close;
    function AtColon: Boolean;
    procedure SkipTo(const AEnd: string);
    procedure BareWord(ALine, ACol: Integer);
    procedure Scan;
    procedure Run;
  end;

constructor TJsonScan.Create(const AText: string; ALits: TList<TStringLiteral>; AInfo: TList<TNodeInfo>; AMask: TSecretMask);
begin
  inherited Create;
  Text:= AText;
  Lits:= ALits;
  Info:= AInfo;
  Mask:= AMask;
  Stack:= TList<TJsonFrame>.Create;
  I:= 1;
  Line:= 1;
  LineStart:= 1;
end;

destructor TJsonScan.Destroy;
begin
  Stack.Free;
  inherited Destroy;
end;

function TJsonScan.Path: string;
var
  F: TJsonFrame;
begin
  Result:= '';
  for F in Stack do
    if F.Key <> '' then Result:= Result + IfThen(Result <> '', '.') + F.Key;
end;

function TJsonScan.InObject: Boolean;
begin
  Result:= (Stack.Count > 0) and Stack.Last.IsObject;
end;

{ Reads a JSON string whose opening quote is at I; leaves I after the closing
  quote. False on an unterminated string (the scan stops there). }
function TJsonScan.ReadString(out AValue: string): Boolean;
var
  Sb  : TStringBuilder;
  Ch  : Char;
  Code: Integer;
begin
  Result:= False;
  AValue:= '';
  Sb:= TStringBuilder.Create;
  try
    Inc(I);
    while I <= Length(Text) do
    begin
      Ch:= Text[I];
      if CharInSet(Ch, [#10, #13]) then Exit;
      if Ch = '"' then
      begin
        Inc(I);
        AValue:= Sb.ToString;
        Exit(True);
      end;
      if (Ch = '\') and (I < Length(Text)) then
      begin
        Inc(I);
        case Text[I] of
          'n', 't', 'r', 'b', 'f': Sb.Append(' ');   { a control escape is white space in a text node }
          'u':
            begin
              if (I + HEX_DIGITS <= Length(Text)) and TryStrToInt('$' + Copy(Text, I + 1, HEX_DIGITS), Code) then
              begin
                Sb.Append(Char(Code));
                Inc(I, HEX_DIGITS);
              end;
            end;
        else
          Sb.Append(Text[I]);   { \" \\ \/ }
        end;
      end
      else Sb.Append(Ch);
      Inc(I);
    end;
  finally
    Sb.Free;
  end;
end;

procedure TJsonScan.Value(const AValue: string; ALine, ACol: Integer);
var
  Node: TRawNode;
begin
  if InObject and (Pending = '') then Exit;   { malformed: a value without its key may be anything }
  Node.Kind  := KIND_JSON_VALUE;
  Node.Owner := Path;
  Node.Key   := if InObject then Pending else '';
  Node.Value := AValue;
  Node.Secret:= (Stack.Count > 0) and (Stack.Last.Secret or IsAccountList(Stack.Last.Key));
  Node.Line  := ALine;
  Node.Col   := ACol;
  Node.EndCol:= I - LineStart + 1;
  AddMasked(Lits, Info, Mask, Node);
  if InObject then Pending:= '';
end;

procedure TJsonScan.Open(AIsObject: Boolean);
var
  F: TJsonFrame;
begin
  F.IsObject:= AIsObject;
  F.Secret:= (Stack.Count > 0) and Stack.Last.Secret or (InObject and Mask.IsSecretKey(Pending));
  F.Key:= if InObject then Mask.MaskKey(Pending) else '';
  F.From:= Info.Count;
  Stack.Add(F);
  Pending:= '';
  ExpectKey:= AIsObject;
  Inc(I);
end;

{ Leaves the innermost object or array; what one of its values names is now known. }
procedure TJsonScan.Close;
begin
  if Stack.Count = 0 then Exit;
  MaskSiblings(Lits, Info, Stack.Last.From);
  Stack.Delete(Stack.Count - 1);
end;

{ True when the next character that is not white space is a colon. }
function TJsonScan.AtColon: Boolean;
begin
  var K: Integer:= I;
  while (K <= Length(Text)) and (Text[K] <= ' ') do Inc(K);
  Result:= (K <= Length(Text)) and (Text[K] = ':');
end;

{ Skips to behind AEnd, counting lines; a #10 AEnd itself is left to the scan. }
procedure TJsonScan.SkipTo(const AEnd: string);
begin
  var Stop: Integer:= Pos(AEnd, Text, I);
  if Stop = 0 then Stop:= Length(Text) + 1
  else if AEnd <> #10 then Inc(Stop, Length(AEnd));
  while I < Stop do
  begin
    if (I <= Length(Text)) and (Text[I] = #10) then
    begin
      Inc(Line);
      LineStart:= I + 1;
    end;
    Inc(I);
  end;
end;

{ A run of letters and digits: a number, true, false or null is a value, anything else is malformed. }
procedure TJsonScan.BareWord(ALine, ACol: Integer);
var
  Num: Double;
begin
  var Start: Integer:= I;
  while (I <= Length(Text)) and (Text[I].IsLetterOrDigit or CharInSet(Text[I], ['+', '-', '.', '_', '$', '@', '#', '!'])) do Inc(I);
  var Word: string:= Copy(Text, Start, I - Start);
  if MatchStr(Word, ['true', 'false', 'null']) or TryStrToFloat(Word, Num, TFormatSettings.Invariant) then Value(Word, ALine, ACol);
end;

procedure TJsonScan.Run;
begin
  Scan;
  while Stack.Count > 0 do Close;   { a truncated file: its open frames are judged as they are }
end;

procedure TJsonScan.Scan;
var
  Ch  : Char;
  S   : string;
  L, C: Integer;
begin
  while I <= Length(Text) do
  begin
    Ch:= Text[I];
    L:= Line;
    C:= I - LineStart + 1;
    case Ch of
      #10:
        begin
          Inc(I);
          Inc(Line);
          LineStart:= I;
        end;
      '{': Open(True);
      '[': Open(False);
      '}', ']':
        begin
          Close;
          Pending:= '';
          ExpectKey:= False;
          Inc(I);
        end;
      ',':
        begin
          ExpectKey:= InObject;
          Pending:= if InObject then '' else Pending;
          Inc(I);
        end;
      '"':
        begin
          if not ReadString(S) then Exit;
          if InObject and ExpectKey then
          begin
            Pending:= if AtColon then S else '';
            ExpectKey:= False;
          end
          else Value(S, L, C);
        end;
      '''', '`': { no JSON string: its text is not read }
        begin
          repeat Inc(I) until (I > Length(Text)) or CharInSet(Text[I], [Ch, #10]);
          if (I <= Length(Text)) and (Text[I] = Ch) then Inc(I);
        end;
      '/':
        if Copy(Text, I, 2) = '//' then SkipTo(#10)
        else if Copy(Text, I, 2) = '/*' then SkipTo('*/')
        else Inc(I);
    else
      if Ch.IsLetterOrDigit or (Ch = '-') then BareWord(L, C)
      else Inc(I);   { ':', whitespace, anything malformed }
    end;
  end;
end;

procedure ParseJson(const AText: string; ALits: TList<TStringLiteral>; AInfo: TList<TNodeInfo>; AMask: TSecretMask);
var
  Scan: TJsonScan;
begin
  Scan:= TJsonScan.Create(AText, ALits, AInfo, AMask);
  try
    Scan.Run;
  finally
    Scan.Free;
  end;
end;

{ ---- .pdf ---- }

{ 0-based offset of ANeedle (ASCII) in AData at or after AFrom; -1 when absent. }
function FindBytes(const AData: TBytes; const ANeedle: string; AFrom: Integer): Integer;
var
  P, K: Integer;
  Ok  : Boolean;
begin
  for P:= Max(AFrom, 0) to Length(AData) - Length(ANeedle) do
  begin
    Ok:= True;
    for K:= 1 to Length(ANeedle) do
      if AData[P + K - 1] <> Ord(ANeedle[K]) then
      begin
        Ok:= False;
        Break;
      end;
    if Ok then Exit(P);
  end;
  Result:= -1;
end;

{ Bytes as Latin-1 text: one char per byte. }
function Latin1(const AData: TBytes; AFrom, ACount: Integer): string;
var
  K: Integer;
begin
  SetLength(Result, Max(ACount, 0));
  for K:= 1 to Length(Result) do Result[K]:= Char(AData[AFrom + K - 1]);
end;

function Inflate(const AData: TBytes; out AOut: TBytes): Boolean;
var
  Src: TBytesStream;
  Dst: TBytesStream;
  Z  : TZDecompressionStream;
  Buf: TBytes;
  Got: Integer;
begin
  AOut:= nil;
  Src:= TBytesStream.Create(AData);
  Dst:= TBytesStream.Create;
  try
    try
      Z:= TZDecompressionStream.Create(Src);
      try
        SetLength(Buf, INFLATE_CHUNK);
        repeat
          Got:= Z.Read(Buf[0], INFLATE_CHUNK);
          if Got > 0 then Dst.WriteBuffer(Buf[0], Got);
        until Got <= 0;
      finally
        Z.Free;
      end;
      AOut:= Copy(Dst.Bytes, 0, Dst.Size);
      Result:= True;
    except
      on EZLibError do Result:= False;   { a corrupt or truncated stream yields no text, by contract }
    end;
  finally
    Dst.Free;
    Src.Free;
  end;
end;

{ The text a content stream shows: literal strings inside BT..ET, word gaps from
  Td/TD/T*/'/" and large negative TJ displacements. Hex strings are skipped. }
type
  TPdfScan = record
    S     : string;
    K     : Integer;
    InText: Boolean;
    Sb    : TStringBuilder;
    procedure Emit(ACh: Char);
    procedure SkipComment;
    procedure ReadEscape;
    procedure ReadLiteral;
    procedure SkipHex;
    procedure ReadOperator;
    procedure ReadNumber;
  end;

procedure TPdfScan.Emit(ACh: Char);
begin
  if InText then Sb.Append(ACh);
end;

procedure TPdfScan.SkipComment;
begin
  while (K <= Length(S)) and not CharInSet(S[K], [#10, #13]) do Inc(K);
end;

{ At the char after a backslash inside a literal string; leaves K after the escape. }
procedure TPdfScan.ReadEscape;
var
  Code: Integer;
  N   : Integer;
begin
  if CharInSet(S[K], ['0'..'7']) then
  begin
    Code:= 0;
    N:= 0;
    while (N < OCTAL_DIGITS) and (K <= Length(S)) and CharInSet(S[K], ['0'..'7']) do
    begin
      Code:= Code * OCTAL_BASE + Ord(S[K]) - Ord('0');
      Inc(K);
      Inc(N);
    end;
    Emit(Char(Code and BYTE_MASK));
    Exit;
  end;
  if CharInSet(S[K], ['n', 'r', 't']) then Emit(' ')
  else if not CharInSet(S[K], [#10, #13]) then Emit(S[K]);   { an escaped line break continues the string }
  Inc(K);
end;

{ At '(' -- a literal string with balanced parentheses; leaves K after its ')'. }
procedure TPdfScan.ReadLiteral;
var
  Depth: Integer;
begin
  Depth:= 1;
  Inc(K);
  while (K <= Length(S)) and (Depth > 0) do
  begin
    if S[K] = '\' then
    begin
      Inc(K);
      if K <= Length(S) then ReadEscape;
      Continue;
    end;
    if S[K] = '(' then Inc(Depth)
    else if S[K] = ')' then Dec(Depth);
    if Depth > 0 then Emit(S[K]);
    Inc(K);
  end;
end;

procedure TPdfScan.SkipHex;
begin
  while (K <= Length(S)) and (S[K] <> '>') do Inc(K);
  Inc(K);
end;

procedure TPdfScan.ReadOperator;
var
  Start: Integer;
  Tok  : string;
begin
  Start:= K;
  while (K <= Length(S)) and CharInSet(S[K], ['A'..'Z', 'a'..'z', '''', '"', '*']) do Inc(K);
  Tok:= Copy(S, Start, K - Start);
  if Tok = 'BT' then InText:= True
  else if Tok = 'ET' then
  begin
    Emit(' ');
    InText:= False;
  end
  else if MatchStr(Tok, ['Td', 'TD', 'T*', '''', '"']) then Emit(' ');
end;

procedure TPdfScan.ReadNumber;
var
  Start: Integer;
  Num  : Double;
begin
  Start:= K;
  while (K <= Length(S)) and CharInSet(S[K], ['0'..'9', '-', '+', '.']) do Inc(K);
  if TryStrToFloat(Copy(S, Start, K - Start), Num, TFormatSettings.Invariant) and (Num <= PDF_WORD_GAP) then Emit(' ');
end;

function ContentText(const AContent: string): string;
var
  Scan: TPdfScan;
  Ch  : Char;
begin
  Scan:= Default(TPdfScan);
  Scan.S:= AContent;
  Scan.K:= 1;
  Scan.Sb:= TStringBuilder.Create;
  try
    while Scan.K <= Length(AContent) do
    begin
      Ch:= AContent[Scan.K];
      if Ch = '%' then Scan.SkipComment
      else if Ch = '(' then Scan.ReadLiteral
      else if (Ch = '<') and (Scan.K < Length(AContent)) and (AContent[Scan.K + 1] <> '<') then Scan.SkipHex
      else if CharInSet(Ch, ['A'..'Z', 'a'..'z', '''', '"', '*']) then Scan.ReadOperator
      else if CharInSet(Ch, ['0'..'9', '-', '+', '.']) then Scan.ReadNumber
      else Inc(Scan.K);
    end;
    Result:= Scan.Sb.ToString;
  finally
    Scan.Sb.Free;
  end;
end;

{ True when AText is mostly letters, digits and spaces: real prose, not a
  misread glyph-id string. }
function LooksLikeText(const AText: string): Boolean;
var
  Ch  : Char;
  Good: Integer;
begin
  if Length(AText) < PDF_MIN_TEXT_LEN then Exit(False);
  Good:= 0;
  for Ch in AText do
    if Ch.IsLetterOrDigit or (Ch = ' ') then Inc(Good);
  Result:= Good * PCT >= Length(AText) * PDF_MIN_TEXT_PCT;
end;

{ Emits AText (already collapsed) as pieces of at most PDF_NODE_CHARS, cut at spaces. }
procedure AddPdfPieces(ALits: TList<TStringLiteral>; const AText: string; AStream: Integer; var AOrdinal: Integer);
var
  Rest: string;
  Cut : Integer;
begin
  Rest:= AText;
  while Rest <> '' do
  begin
    Cut:= Length(Rest);
    if Cut > PDF_NODE_CHARS then
    begin
      Cut:= PDF_NODE_CHARS;
      while (Cut > 1) and (Rest[Cut] <> ' ') do Dec(Cut);
      if Cut <= 1 then Cut:= PDF_NODE_CHARS;
    end;
    Inc(AOrdinal);
    AddLit(ALits, KIND_PDF_TEXT, 'text stream ' + IntToStr(AStream), Copy(Rest, 1, Cut),
      AOrdinal, 1, 1);
    Rest:= TrimLeft(Copy(Rest, Cut + 1, MaxInt));
  end;
end;

{ True when the stream dictionary allows reading: no filter, or /FlateDecode
  alone; and the stream is not an image. AFlate tells which. }
function StreamReadable(const ADict: string; out AFlate: Boolean): Boolean;
const
  OTHER_FILTERS: array[0..7] of string = ('/DCTDecode', '/ASCII85Decode', '/LZWDecode', '/JPXDecode',
    '/CCITTFaxDecode', '/JBIG2Decode', '/RunLengthDecode', '/ASCIIHexDecode');
var
  F: string;
begin
  AFlate:= ContainsStr(ADict, '/FlateDecode');
  Result:= not (ContainsStr(ADict, '/Image') or ContainsStr(ADict, '/XRef') or ContainsStr(ADict, '/ObjStm'));
  if Result then
    for F in OTHER_FILTERS do
      if ContainsStr(ADict, F) then Exit(False);
  if Result and ContainsStr(ADict, '/Filter') and not AFlate then Result:= False;
end;

procedure ParsePdf(const AData: TBytes; ALits: TList<TStringLiteral>; AMask: TSecretMask);
var
  P, S, B, E: Integer;
  Dict      : string;
  Flate     : Boolean;
  Body      : TBytes;
  Plain     : TBytes;
  Text      : string;
  StreamNo  : Integer;
  Ordinal   : Integer;
  ObjAt     : Integer;
begin
  if FindBytes(AData, '/Encrypt', 0) >= 0 then Exit;
  P:= 0;
  StreamNo:= 0;
  Ordinal:= 0;
  while True do
  begin
    S:= FindBytes(AData, 'stream', P);
    if S < 0 then Break;
    if (S >= Length('end')) and (Latin1(AData, S - Length('end'), Length('end')) = 'end') then
    begin
      P:= S + Length('stream');
      Continue;
    end;
    Dict:= Latin1(AData, Max(0, S - PDF_DICT_WINDOW), S - Max(0, S - PDF_DICT_WINDOW));
    ObjAt:= LastDelimiter('j', Dict);   { the 'obj' that opens this object, when inside the window }
    if (ObjAt >= Length('obj')) and (Copy(Dict, ObjAt - Length('obj') + 1, Length('obj')) = 'obj') then Dict:= Copy(Dict, ObjAt + 1, MaxInt);
    B:= S + Length('stream');
    if (B < Length(AData)) and (AData[B] = BYTE_CR) then Inc(B);
    if (B < Length(AData)) and (AData[B] = BYTE_LF) then Inc(B);
    E:= FindBytes(AData, 'endstream', B);
    if E < 0 then Break;
    P:= E + Length('endstream');
    if not StreamReadable(Dict, Flate) then Continue;
    Body:= Copy(AData, B, E - B);
    if Flate then
    begin
      if not Inflate(Body, Plain) then Continue;
    end
    else Plain:= Body;
    Text:= Collapse(ContentText(Latin1(Plain, 0, Length(Plain))), MaxInt);
    if not LooksLikeText(Text) then Continue;
    Inc(StreamNo);
    AddPdfPieces(ALits, AMask.MaskText(Text), StreamNo, Ordinal);
  end;
end;

{ ---- the parser ---- }

function IsTextDocExt(const AExt: string): Boolean;
begin
  Result:= MatchText(AExt, ['.md', '.ini', '.json', '.pdf']);
end;

function IsRawBytesDocExt(const AExt: string): Boolean;
begin
  Result:= SameText(AExt, '.pdf');
end;

function TTextDocParser.LanguageName: string;
begin
  Result:= 'text';
end;

function TTextDocParser.FileExtensions: TArray<string>;
begin
  Result:= ['.ini', '.json', '.pdf'];
end;

function TTextDocParser.Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
var
  Lits: TList<TStringLiteral>;
  Info: TList<TNodeInfo>;
  Mask: TSecretMask;
  Ext : string;
begin
  Result:= Default(TParseResult);
  Ext:= ExtractFileExt(AFilePath);
  Lits:= TList<TStringLiteral>.Create;
  Info:= TList<TNodeInfo>.Create;
  Mask:= TSecretMask.Create;
  try
    if SameText(Ext, '.ini') then ParseIni(Utf8Text(ASource), Lits, Info, Mask)
    else if SameText(Ext, '.json') then ParseJson(Utf8Text(ASource), Lits, Info, Mask)
    else if SameText(Ext, '.pdf') then ParsePdf(ASource, Lits, Mask);
    Result.Literals:= Lits.ToArray;
  finally
    Mask.Free;
    Info.Free;
    Lits.Free;
  end;
end;

end.
