unit DRagLint.V313.ComponentNames;

{ drag-lint 2.13: FindComponent('Name') where the form has no component of that name. The program compiles, and FindComponent returns nil when it
  runs; after a component was deleted from the form, the only place that still names it can be such a string.

  A lookup counts when its form is certain: FindComponent of the class itself in a method, or of a variable, field or parameter whose class has a
  form file. The name counts when it is a literal, a constant, or an element of a constant array, also through `for .. in`. A name exists when
    - the form file has it, or that of an ancestor, of a frame on the form, or of a descendant (the object can be one);
    - it is the name of a form or data module itself (an owned form is found by it);
    - code gives it to a Name property, also in parts: 'Row' + IntToStr(I), Format('Row%d', [I]);
    - another string of the project has it: a routine may create the component with it.
  One name can be looked up at several places, such as in the form and then in its owner: it is reported only when every place is certain and none
  finds it. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: FindComponent gets the name of a component that is not on the form.</summary>
  RULE_COMPONENT_NAME_UNKNOWN = 'findcomponent-name-not-on-form';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  TV313ComponentNameRules = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks every FindComponent of the project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per name, at the literal.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  FireDAC.Comp.Client,
  DRagLint.Lint.DfmLoad,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support;

const
  FIND_COMPONENT = 'FindComponent';
  FORM_EXT = '.dfm';
  NO_FORM = -1;
  { a call or a constant name is read this many lines on }
  CALL_LINES = 12;
  { the ancestors of forms that bring no component along; the chain ends there when no library index is given }
  EMPTY_ROOTS: array[0..8] of string = ('TForm', 'TCustomForm', 'TFrame', 'TCustomFrame', 'TDataModule', 'TScrollingWinControl', 'TWinControl', 'TComponent', 'TObject');

type
  TPlace = record
    FilePath: string;
    Line, Col: Integer;
    function Key(const pName: string): string;
  end;

  { A form, frame or data module of the project: the first object of its form file. }
  TFormFile = record
    Path, Name, ClassName: string;
    FileId: Int64;
    { the forms among its ancestors, and whether every ancestor is known }
    Ancestors: TArray<Integer>;
    IsKnown: Boolean;
  end;

  { One name at one call. }
  TLookup = record
    Name, Constant: string;
    Literal, Call: TPlace;
    Form: Integer; { NO_FORM = the object is not certain }
  end;

  TSymbolAt = record
    Id: Int64;
    Kind, Name, Signature, FilePath: string;
    StartLine, EndLine: Integer;
  end;

  { A call of FindComponent. }
  TCall = record
    Place: TPlace;
    FileId, RoutineId: Int64;
    RoutineLine: Integer; { where the text of its routine starts }
  end;

  TComponentNames = class
  strict private
    FCtx: TV151ProjectCtx;
    FIndex: TIndexReader;
    FForms: TArray<TFormFile>;
    FNames: TDictionary<Integer, TDictionary<string, Boolean>>;
    FLookups: TObjectDictionary<string, TList<TLookup>>; { by the literal }
    FOrder: TList<string>;
    FLiterals: TDictionary<string, Boolean>; { the literals that are looked up }
    FGiven: TDictionary<string, Boolean>; { names that code gives; nil = not read yet }
    FStarts: TArray<string>;
    procedure LoadForms;
    procedure LoadAncestors;
    function FormOf(const pClass, pUnitPath: string): Integer;
    function NamesOf(pForm: Integer): TDictionary<string, Boolean>;
    procedure AddFrames(pForm: Integer; pNames: TDictionary<string, Boolean>);
    procedure ReadCalls;
    procedure ReadCall(const pCall: TCall);
    function ClassAround(pSymbolId: Int64; out pUnitPath: string): string;
    function FormOfCall(const pCall: TCall): Integer;
    function SymbolAt(pFileId: Int64; const pPlace: TPlace; const pName: string; out pSymbol: TSymbolAt): Boolean;
    function IsWritten(const pSymbol: TSymbolAt): Boolean;
    procedure AddLiterals(const pFrom: TPlace; const pCode, pRaw, pConstant: string; const pCall: TCall; pForm: Integer);
    procedure AddConstant(const pPlace: TPlace; const pName: string; const pCall: TCall; pForm: Integer);
    procedure AddLoopValues(const pName: string; const pCall: TCall; pForm: Integer);
    procedure AddLookup(const pGroup: string; const pLookup: TLookup);
    function Finds(const pLookup: TLookup): Boolean;
    function IsElsewhere(const pName: string): Boolean;
    procedure LoadGiven;
    function IsGiven(const pName: string): Boolean;
    function FindingOf(const pLookup: TLookup): TLintFinding;
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ ---------- text ---------- }

function TPlace.Key(const pName: string): string;
begin
  Result:= Format('%s|%d|%s', [FilePath.ToLower, Line, pName.ToLower]);
end;

{ The place pOffset characters behind pFrom; pText starts at pFrom. }
function PlaceBehind(const pFrom: TPlace; const pText: string; pOffset: Integer): TPlace;
begin
  Result:= pFrom;
  for var I:= 1 to pOffset do
    if pText[I] = #10 then
    begin
      Inc(Result.Line);
      Result.Col:= 1;
    end
    else
      Inc(Result.Col);
end;

{ The offset behind the bracket that closes the one at pOpen (1-based); 0 = it is not in the text. }
function BehindBracket(const pCode: string; pOpen: Integer): Integer;
begin
  Result:= 0;
  var Depth:= 0;
  for var I:= pOpen to pCode.Length do
  begin
    if CharInSet(pCode[I], ['(', '[']) then
      Inc(Depth)
    else if CharInSet(pCode[I], [')', ']']) then
      Dec(Depth);
    if Depth = 0 then
      Exit(I + 1);
  end;
end;

{ `Names[I, J]`, `Names[I][J]`: only brackets behind the name. }
function IsElementOf(const pCode: string; pNameLength: Integer): Boolean;
begin
  var At:= pNameLength + 1;
  while (At <= pCode.Length) and (At > 0) do
    if pCode[At] <= ' ' then
      Inc(At)
    else if pCode[At] = '[' then
      At:= BehindBracket(pCode, At)
    else
      Exit(False);
  Result:= At > 0;
end;

{ The value behind the `=` of a constant, up to the semicolon; pOffset = where it starts in pCode (0-based). }
function ConstantValue(const pCode: string; out pOffset: Integer): string;
begin
  Result:= '';
  pOffset:= 0;
  var Depth:= 0;
  for var I:= 1 to pCode.Length do
    case pCode[I] of
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      '=': if (Depth = 0) and (pOffset = 0) then
        pOffset:= I;
      ';': if (Depth = 0) and (pOffset > 0) then
        Exit(Copy(pCode, pOffset + 1, I - pOffset - 1));
    end;
end;

{ ---------- forms ---------- }

constructor TComponentNames.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FIndex:= TIndexReader.Create(pCtx.Store);
  FNames:= TObjectDictionary<Integer, TDictionary<string, Boolean>>.Create([doOwnsValues]);
  FLookups:= TObjectDictionary<string, TList<TLookup>>.Create([doOwnsValues]);
  FOrder:= TList<string>.Create;
  FLiterals:= TDictionary<string, Boolean>.Create;
end;

destructor TComponentNames.Destroy;
begin
  FGiven.Free;
  FLiterals.Free;
  FOrder.Free;
  FLookups.Free;
  FNames.Free;
  FIndex.Free;
  inherited;
end;

procedure TComponentNames.LoadForms;
begin
  var Query:= FIndex.Open('SELECT f.path, o.name, o.class_name, o.file_id FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE o.depth = 0 ORDER BY f.path', []);
  try
    while not Query.Eof do
    begin
      var Form:= Default(TFormFile);
      Form.Path:= Query.Fields[0].AsString;
      Form.Name:= Query.Fields[1].AsString;
      Form.ClassName:= Query.Fields[2].AsString;
      Form.FileId:= Query.Fields[3].AsLargeInt;
      FForms:= FForms + [Form];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The form of a class; pUnitPath = the unit that declares the class, '' = not known: then only one form may have the class name. }
function TComponentNames.FormOf(const pClass, pUnitPath: string): Integer;
begin
  Result:= NO_FORM;
  for var I:= 0 to High(FForms) do
    if SameText(FForms[I].ClassName, pClass) and ((pUnitPath = '') or SameText(ChangeFileExt(FForms[I].Path, ''), ChangeFileExt(pUnitPath, ''))) then
    begin
      if Result <> NO_FORM then
        Exit(NO_FORM);
      Result:= I;
    end;
end;

procedure TComponentNames.LoadAncestors;
begin
  var Chains:= NewDfmClassChains(FCtx.Store, FCtx.LibStore, []);
  for var I:= 0 to High(FForms) do
  begin
    var Found:= Chains.ChainsOf(FForms[I].ClassName, FForms[I].Path);
    if Length(Found) <> 1 then
      Continue;
    var Chain:= Found[0];
    FForms[I].IsKnown:= Chain.Known or MatchText(TypeLeaf(Chain.Missing), EMPTY_ROOTS);
    for var J:= 1 to High(Chain.Names) do
    begin
      var Ancestor:= FormOf(Chain.Names[J], Chain.Files[J]);
      if Ancestor <> NO_FORM then
        FForms[I].Ancestors:= FForms[I].Ancestors + [Ancestor]
      else if not MatchText(Chain.Names[J], EMPTY_ROOTS) and FileExists(ChangeFileExt(Chain.Files[J], FORM_EXT)) then
        FForms[I].IsKnown:= False; { a form file that the index does not have }
    end;
  end;
end;

{ What stands in the form file and in the frames on it. }
function TComponentNames.NamesOf(pForm: Integer): TDictionary<string, Boolean>;
begin
  if FNames.TryGetValue(pForm, Result) then
    Exit;
  Result:= TDictionary<string, Boolean>.Create;
  FNames.Add(pForm, Result);
  var Query:= FIndex.Open('SELECT name FROM dfm_objects WHERE file_id = :p0', [FForms[pForm].FileId]);
  try
    while not Query.Eof do
    begin
      Result.AddOrSetValue(Query.Fields[0].AsString.ToLower, True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
  AddFrames(pForm, Result);
end;

procedure TComponentNames.AddFrames(pForm: Integer; pNames: TDictionary<string, Boolean>);
begin
  var Frames: TArray<Integer>:= nil;
  var Query:= FIndex.Open('SELECT DISTINCT class_name FROM dfm_objects WHERE file_id = :p0 AND obj_kind = ''inline''', [FForms[pForm].FileId]);
  try
    while not Query.Eof do
    begin
      var Frame:= FormOf(Query.Fields[0].AsString, '');
      if (Frame <> NO_FORM) and (Frame <> pForm) then
        Frames:= Frames + [Frame];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
  for var Frame in Frames do
    for var Name in NamesOf(Frame).Keys do
      pNames.AddOrSetValue(Name, True);
end;

function TComponentNames.Finds(const pLookup: TLookup): Boolean;
begin
  var Name:= pLookup.Name.ToLower;
  Result:= NamesOf(pLookup.Form).ContainsKey(Name);
  for var Ancestor in FForms[pLookup.Form].Ancestors do
    Result:= Result or NamesOf(Ancestor).ContainsKey(Name);
  for var I:= 0 to High(FForms) do
  begin
    if Result then
      Exit;
    Result:= SameText(FForms[I].Name, Name);
    if not Result and (TArray.IndexOf<Integer>(FForms[I].Ancestors, pLookup.Form) >= 0) then
      Result:= NamesOf(I).ContainsKey(Name);
  end;
end;

{ ---------- lookups ---------- }

function TComponentNames.SymbolAt(pFileId: Int64; const pPlace: TPlace; const pName: string; out pSymbol: TSymbolAt): Boolean;
begin
  pSymbol:= Default(TSymbolAt);
  var Query:= FIndex.Open('SELECT s.id, s.kind, s.name, s.signature, f.path, s.start_line, s.end_line FROM refs r JOIN symbols s ON s.id = r.symbol_id ' +
    'JOIN files f ON f.id = s.file_id WHERE r.file_id = :p0 AND r.start_line = :p1 AND r.start_col = :p2 AND r.name_text = :p3 COLLATE NOCASE LIMIT 1',
    [pFileId, pPlace.Line, pPlace.Col, pName]);
  try
    Result:= not Query.Eof;
    if not Result then
      Exit;
    pSymbol.Id:= Query.Fields[0].AsLargeInt;
    pSymbol.Kind:= Query.Fields[1].AsString;
    pSymbol.Name:= Query.Fields[2].AsString;
    pSymbol.Signature:= Query.Fields[3].AsString;
    pSymbol.FilePath:= Query.Fields[4].AsString;
    pSymbol.StartLine:= Query.Fields[5].AsInteger;
    pSymbol.EndLine:= Query.Fields[6].AsInteger;
  finally
    Query.Free;
  end;
end;

function TComponentNames.IsWritten(const pSymbol: TSymbolAt): Boolean;
begin
  var Query:= FIndex.Open('SELECT 1 FROM refs WHERE symbol_id = :p0 AND (kind = ''write'' OR access_mode IN (''write'', ''readwrite'', ''var'')) LIMIT 1', [pSymbol.Id]);
  try
    Result:= not Query.Eof;
  finally
    Query.Free;
  end;
end;

{ The class whose method holds the symbol, and the unit that declares the class; '' = no method. }
function TComponentNames.ClassAround(pSymbolId: Int64; out pUnitPath: string): string;
begin
  Result:= '';
  pUnitPath:= '';
  while pSymbolId > 0 do
  begin
    var Query:= FIndex.Open('SELECT s.kind, s.name, s.parent_id, f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.id = :p0', [pSymbolId]);
    try
      if Query.Eof then
        Exit;
      if SameText(Query.Fields[0].AsString, 'class') then
      begin
        pUnitPath:= Query.Fields[3].AsString;
        Exit(Query.Fields[1].AsString);
      end;
      pSymbolId:= if Query.Fields[2].IsNull then 0 else Query.Fields[2].AsLargeInt;
    finally
      Query.Free;
    end;
  end;
end;

{ The form whose components the call looks through. }
function TComponentNames.FormOfCall(const pCall: TCall): Integer;
begin
  Result:= NO_FORM;
  var Source:= FIndex.TextOf(pCall.Place.FilePath);
  var Before:= Source.CodeOf(pCall.RoutineLine, pCall.Place.Line - 1) + #10 + Source.CodeOf(pCall.Place.Line, pCall.Place.Line).Substring(0, pCall.Place.Col - 1);
  var Owner:= TRegEx.Match(Before, '(^|[^\w.\])^])(\w+)\s*\.\s*$');
  if Before.TrimRight.EndsWith('.') and not Owner.Success then
    Exit;
  if Owner.Success and not SameText(Owner.Groups[2].Value, 'Self') then
  begin
    var Start:= Default(TPlace);
    Start.FilePath:= pCall.Place.FilePath;
    Start.Line:= pCall.RoutineLine;
    Start.Col:= 1;
    var Variable: TSymbolAt;
    if SymbolAt(pCall.FileId, PlaceBehind(Start, Before, Owner.Groups[2].Index - 1), Owner.Groups[2].Value, Variable) and MatchText(Variable.Kind, ['var', 'field', 'local_var', 'param', 'property']) then
      Result:= FormOf(TypeLeaf(TRegEx.Replace(Variable.Signature, '\s*=.*$', '')), '');
    Exit;
  end;
  { inside `with` the call can go to another object }
  if not Owner.Success and TRegEx.IsMatch(Before, '\bwith\b', [roIgnoreCase]) then
    Exit;
  var UnitPath: string;
  var Around:= ClassAround(pCall.RoutineId, UnitPath);
  if Around <> '' then
    Result:= FormOf(Around, UnitPath);
end;

procedure TComponentNames.AddLookup(const pGroup: string; const pLookup: TLookup);
begin
  var Places: TList<TLookup>;
  if not FLookups.TryGetValue(pGroup, Places) then
  begin
    Places:= TList<TLookup>.Create;
    FLookups.Add(pGroup, Places);
    FOrder.Add(pGroup);
  end;
  Places.Add(pLookup);
  FLiterals.AddOrSetValue(pLookup.Literal.Key(pLookup.Name), True);
end;

{ Every literal that stands alone between brackets and commas. pCode and pRaw start at pFrom. }
procedure TComponentNames.AddLiterals(const pFrom: TPlace; const pCode, pRaw, pConstant: string; const pCall: TCall; pForm: Integer);
begin
  for var Match in TRegEx.Matches(pCode, '''[^'']*''(?=\s*($|[)\],]))') do
  begin
    var Before:= pCode.Substring(0, Match.Index - 1).TrimRight;
    if (Before <> '') and not CharInSet(Before.Chars[Before.Length - 1], ['(', '[', ',']) then
      Continue;
    var Lookup:= Default(TLookup);
    Lookup.Name:= pRaw.Substring(Match.Index, Match.Length - 2);
    if Lookup.Name.Trim = '' then
      Continue;
    Lookup.Constant:= pConstant;
    Lookup.Literal:= PlaceBehind(pFrom, pCode, Match.Index - 1);
    Lookup.Call:= pCall.Place;
    Lookup.Form:= pForm;
    { two calls in one routine that ask for the same literal belong together: here, and else in the owner }
    var Group:= if pConstant = '' then Format('%d|%s', [pCall.RoutineId, Lookup.Name.ToLower]) else Format('%s|%d|%d', [Lookup.Literal.FilePath.ToLower, Lookup.Literal.Line, Lookup.Literal.Col]);
    AddLookup(Group, Lookup);
  end;
end;

procedure TComponentNames.AddConstant(const pPlace: TPlace; const pName: string; const pCall: TCall; pForm: Integer);
begin
  var Constant: TSymbolAt;
  if not SymbolAt(pCall.FileId, pPlace, pName, Constant) or not SameText(Constant.Kind, 'const') or IsWritten(Constant) then
    Exit;
  var Source:= FIndex.TextOf(Constant.FilePath);
  if not Source.Readable then
    Exit;
  var Start:= Default(TPlace);
  Start.FilePath:= Constant.FilePath;
  Start.Line:= Constant.StartLine;
  Start.Col:= 1;
  var Code:= Source.CodeOf(Constant.StartLine, Constant.EndLine);
  var NameAt:= TRegEx.Match(Code, '\b' + Constant.Name + '\b', [roIgnoreCase]);
  if not NameAt.Success then
    Exit;
  var Skipped:= NameAt.Index - 1;
  var Offset: Integer;
  var Value:= ConstantValue(Code.Substring(Skipped) + ';', Offset);
  AddLiterals(PlaceBehind(Start, Code, Skipped + Offset), Value, Source.RawOf(Constant.StartLine, Constant.EndLine).Substring(Skipped + Offset, Value.Length), Constant.Name, pCall, pForm);
end;

{ The loop variable of a loop over a constant array is the argument of the call. }
procedure TComponentNames.AddLoopValues(const pName: string; const pCall: TCall; pForm: Integer);
begin
  var Start:= Default(TPlace);
  Start.FilePath:= pCall.Place.FilePath;
  Start.Line:= pCall.RoutineLine;
  Start.Col:= 1;
  var Before:= FIndex.TextOf(Start.FilePath).CodeOf(pCall.RoutineLine, pCall.Place.Line);
  var Loops:= TRegEx.Matches(Before, '\bfor\s+(?:var\s+)?' + pName + '\b(?:\s*:\s*\w+)?\s+in\s+(\w+)\s+do\b', [roIgnoreCase]);
  if Loops.Count = 1 then
    AddConstant(PlaceBehind(Start, Before, Loops[0].Groups[1].Index - 1), Loops[0].Groups[1].Value, pCall, pForm);
end;

procedure TComponentNames.ReadCall(const pCall: TCall);
begin
  var Source:= FIndex.TextOf(pCall.Place.FilePath);
  if not Source.Readable then
    Exit;
  var From:= pCall.Place.Col - 1 + FIND_COMPONENT.Length;
  var Code:= Source.CodeOf(pCall.Place.Line, pCall.Place.Line + CALL_LINES);
  var Open:= TRegEx.Match(Code.Substring(From), '^\s*\(\s*');
  if not Open.Success then
    Exit;
  var Close:= BehindBracket(Code, From + Pos('(', Open.Value));
  if Close = 0 then
    Exit;
  var First:= From + Open.Length;
  var Argument:= Code.Substring(First, Close - 2 - First).TrimRight;
  var Start:= Default(TPlace);
  Start.FilePath:= pCall.Place.FilePath;
  Start.Line:= pCall.Place.Line;
  Start.Col:= 1;
  Start:= PlaceBehind(Start, Code, First);
  var Form:= FormOfCall(pCall);
  if Argument.StartsWith('''') then
  begin
    AddLiterals(Start, Argument, Source.RawOf(pCall.Place.Line, pCall.Place.Line + CALL_LINES).Substring(First, Argument.Length), '', pCall, Form);
    Exit;
  end;
  var Name:= TRegEx.Match(Argument, '^\w+');
  if not Name.Success or not IsElementOf(Argument, Name.Length) then
    Exit;
  AddConstant(Start, Name.Value, pCall, Form);
  AddLoopValues(Name.Value, pCall, Form);
end;

procedure TComponentNames.ReadCalls;
begin
  var Calls: TArray<TCall>:= nil;
  { a routine of the project with that name is another one: its calls are bound }
  var Query:= FIndex.Open('SELECT DISTINCT f.path, r.file_id, r.start_line, r.start_col, r.enclosing_symbol_id, COALESCE(s.impl_start_line, s.start_line) FROM refs r ' +
    'JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE r.name_text = :p0 COLLATE NOCASE AND r.kind = ''call'' AND r.symbol_id IS NULL ' +
    'ORDER BY f.path, r.start_line, r.start_col', [FIND_COMPONENT]);
  try
    while not Query.Eof do
    begin
      var Call:= Default(TCall);
      Call.Place.FilePath:= Query.Fields[0].AsString;
      Call.FileId:= Query.Fields[1].AsLargeInt;
      Call.Place.Line:= Query.Fields[2].AsInteger;
      Call.Place.Col:= Query.Fields[3].AsInteger;
      Call.RoutineId:= Query.Fields[4].AsLargeInt;
      Call.RoutineLine:= Query.Fields[5].AsInteger;
      if (Call.RoutineLine <= 0) or (Call.RoutineLine > Call.Place.Line) then
        Call.RoutineLine:= Call.Place.Line;
      Calls:= Calls + [Call];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
  for var Call in Calls do
    ReadCall(Call);
end;

{ ---------- names that the form file does not have ---------- }

{ Another string of the project, not one that is looked up. }
function TComponentNames.IsElsewhere(const pName: string): Boolean;
begin
  Result:= False;
  var Query:= FIndex.Open('SELECT f.path, l.start_line FROM string_literals l JOIN files f ON f.id = l.file_id WHERE l.source = ''pas'' AND l.kind NOT IN (''comment'', ''doc'') ' +
    'AND l.text = :p0 COLLATE NOCASE', [pName]);
  try
    while not Query.Eof and not Result do
    begin
      var Place:= Default(TPlace);
      Place.FilePath:= Query.Fields[0].AsString;
      Place.Line:= Query.Fields[1].AsInteger;
      Result:= not FLiterals.ContainsKey(Place.Key(pName));
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ X.Name := 'Row1'; X.Name := 'Row' + ..; X.Name := Format('Row%d', ..) }
procedure TComponentNames.LoadGiven;
begin
  FGiven:= TDictionary<string, Boolean>.Create;
  var Value:= TRegEx.Create('^\s*:=\s*(?:(Format)\s*\(\s*)?''([^'']*)''\s*(\S?)', [roIgnoreCase]);
  var Query:= FIndex.Open('SELECT DISTINCT f.path, r.start_line, r.start_col FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = :p0 COLLATE NOCASE ' +
    'AND (r.kind = ''write'' OR r.access_mode = ''write'')', ['Name']);
  try
    while not Query.Eof do
    begin
      var Source:= FIndex.TextOf(Query.Fields[0].AsString);
      var Line:= Query.Fields[1].AsInteger;
      if Source.Readable then
      begin
        var Given:= Value.Match(Source.RawOf(Line, Line + 1).Substring(Query.Fields[2].AsInteger - 1 + 'Name'.Length));
        if Given.Success then
        begin
          var Text:= Given.Groups[2].Value;
          if (Given.Groups[1].Value = '') and (Given.Groups[3].Value <> '+') then
            FGiven.AddOrSetValue(Text.ToLower, True)
          else if (Text <> '') and not Text.StartsWith('%') then
            FStarts:= FStarts + [Text.Split(['%'])[0]];
        end;
      end;
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TComponentNames.IsGiven(const pName: string): Boolean;
begin
  if FGiven = nil then
    LoadGiven;
  Result:= FGiven.ContainsKey(pName.ToLower);
  for var Start in FStarts do
    Result:= Result or StartsText(Start, pName);
end;

{ ---------- findings ---------- }

function TComponentNames.FindingOf(const pLookup: TLookup): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_COMPONENT_NAME_UNKNOWN;
  Result.Severity:= 'warning';
  Result.FilePath:= pLookup.Literal.FilePath;
  Result.StartLine:= pLookup.Literal.Line;
  Result.StartCol:= pLookup.Literal.Col;
  Result.EndLine:= pLookup.Literal.Line;
  Result.EndCol:= pLookup.Literal.Col + pLookup.Name.Length + 1;
  var Form:= FForms[pLookup.Form];
  Result.Message:= if pLookup.Constant = '' then
    Format('No component "%s" on %s (%s): FindComponent returns nil.', [pLookup.Name, Form.ClassName, ExtractFileName(Form.Path)])
  else
    Format('No component "%s" on %s (%s): FindComponent returns nil for this value of %s, see %s line %d.',
      [pLookup.Name, Form.ClassName, ExtractFileName(Form.Path), pLookup.Constant, ExtractFileName(pLookup.Call.FilePath), pLookup.Call.Line]);
end;

function TComponentNames.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  LoadForms;
  if FForms = nil then
    Exit;
  ReadCalls;
  if FOrder.Count = 0 then
    Exit;
  LoadAncestors;
  for var Group in FOrder do
  begin
    var Places:= FLookups[Group];
    var IsMissing:= True;
    for var Lookup in Places do
      IsMissing:= IsMissing and (Lookup.Form <> NO_FORM) and FForms[Lookup.Form].IsKnown and not Finds(Lookup);
    if IsMissing and not IsElsewhere(Places[0].Name) and not IsGiven(Places[0].Name) then
      Result:= Result + [FindingOf(Places[0])];
  end;
end;

{ ---------- entry points ---------- }

class procedure TV313ComponentNameRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_COMPONENT_NAME_UNKNOWN, 'bug-patterns', 'warning',
    'FindComponent gets the name of a component that is not on the form: it returns nil when the program runs; lint-all only', False));
end;

class function TV313ComponentNameRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_COMPONENT_NAME_UNKNOWN) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  var Names:= TComponentNames.Create(ACtx);
  try
    Result:= Names.Run;
  finally
    Names.Free;
  end;
end;

end.
