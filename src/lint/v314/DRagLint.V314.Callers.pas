unit DRagLint.V314.Callers;

{ What the callers of a routine pass for a parameter, for a rule that would else warn about a value every caller has tested.

  The answer is yes only when every use of the routine is a call the index bound to it with certainty. A routine that can be reached another
  way (virtual, message, published, external, through an interface or as a value), one whose name has a use the index could not bind, one
  of a package or library that is seen from outside, and a run without an index give no. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V314.GapText
  ;

type
  /// <summary>Judges one argument in the unit of the call: the text of that unit, and the argument.</summary>
  TGapArgument = reference to function(const AText: TGapText; const AArgument: TTSNode): Boolean;

/// <summary>True when every caller of the routine around a place passes a value with a property for one parameter.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AAt">A place inside the routine.</param>
/// <param name="AName">Lower-case name; anything but a parameter of the innermost routine gives False.</param>
/// <param name="AIsGood">Asked once per call.</param>
/// <returns>False when there is no call, when one call fails, when a call leaves the parameter out, when the routine gives the parameter
/// a new value, and when not all callers are known.</returns>
/// <remarks>Reads the project index and the units of the callers; not thread-safe. A call in a branch of a conditional directive that the
/// index did not compile is not seen.</remarks>
function GapCallersAllPass(const AUnit: TV210Unit; const AAt: TTSNode; const AName: string; const AIsGood: TGapArgument): Boolean;

implementation

uses
  System.Generics.Collections
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.Config
  , DRagLint.V151.Api
  , DRagLint.V270.CallPaths
  ;

type
  { One routine whose callers are asked for. }
  TAsked = record
    Id: Int64;
    Name: string;
    Position: Integer; { of the parameter, from 0 }
  end;

  { One place where the name of the routine stands. }
  TPlace = record
    Path: string;
    Line: Integer;
    Col: Integer;
    IsCall: Boolean;  { bound to the routine }
    IsOther: Boolean; { bound to something else }
  end;

const
  { the routine itself; a routine that can be called by somebody the index does not show is left out }
  SQL_ROUTINE = 'SELECT s.id, s.name FROM symbols s JOIN files f ON f.id = COALESCE(s.impl_file_id, s.file_id) LEFT JOIN symbols p ON p.id = s.parent_id ' +
    'WHERE f.id = %d AND s.impl_start_line = %d AND s.kind IN (''procedure'', ''function'', ''method'', ''constructor'') ' +
    'AND COALESCE(s.is_virtual, 0) = 0 AND COALESCE(s.generic_params, '''') = '''' AND COALESCE(p.generic_params, '''') = '''' ' +
    'AND COALESCE(s.modifiers, '''') NOT LIKE ''%%published%%'' AND COALESCE(s.modifiers, '''') NOT LIKE ''%%message%%'' ' +
    'AND NOT EXISTS (SELECT 1 FROM dispatch_edges d WHERE s.id IN (d.impl_symbol_id, d.base_symbol_id)) ' +
    'AND (COALESCE(s.section, ''implementation'') = ''implementation'' OR COALESCE(s.modifiers, '''') LIKE ''%%private%%'' ' +
    'OR EXISTS (SELECT 1 FROM symbols WHERE kind = ''program'') AND NOT EXISTS (SELECT 1 FROM symbols WHERE kind = ''package''))';
  SQL_DIRECTIVES = 'SELECT COALESCE(directives, '''') FROM symbols WHERE id = %d';
  FOREIGN = '\b(virtual|dynamic|override|abstract|message|external|export|stdcall|cdecl|safecall|winapi)\b';
  SQL_PARAMETERS = 'SELECT name FROM symbols WHERE parent_id = %d AND kind = ''param'' ORDER BY start_line, start_col, id';
  SQL_PLACES = 'SELECT f.path, r.start_line, r.start_col, COALESCE(ce.target_symbol_id, 0), COALESCE(ce.confidence, ''''), COALESCE(r.symbol_id, 0), ' +
    'COALESCE(r.external_target, ''''), r.kind FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE r.name_text = ''%s'' COLLATE NOCASE ORDER BY f.path, r.start_line, r.start_col';
  C_PATH = 0;  { the columns of SQL_PLACES }
  C_LINE = 1;
  C_COL = 2;
  C_TARGET = 3;
  C_CONFIDENCE = 4;
  C_SYMBOL = 5;
  C_EXTERNAL = 6;
  C_KIND = 7;
  KIND_CALL = 'call';
  CERTAIN = 'certain';
  { the routine gives the parameter another value }
  CHANGED_AFTER = '\s*:=';
  CHANGED_BEFORE = '(?:\b(?:delete|insert|setlength|setstring|fetch|inc|dec|str|val|read|readln)\s*\((?:[^();]*,)?\s*|@\s*)';

{ The routine around the place, when all its callers can be known and AName is one of its parameters. }
function Asked(const ACtx: TV151ProjectCtx; const AUnit: TV210Unit; const ARoutine: TTSNode; const AName: string; out AAsked: TAsked): Boolean;
var
  LAsked: TAsked;
  LFound: Integer;
begin
  LAsked:= Default(TAsked);
  LAsked.Position:= -1;
  LFound:= 0;
  PathQuery(ACtx, Format(SQL_ROUTINE, [AUnit.Ctx.FileId, Integer(ARoutine.StartPoint.Row) + 1]),
    procedure(ARow: TArray<string>)
    begin
      Inc(LFound);
      LAsked.Id:= StrToInt64(ARow[0]);
      LAsked.Name:= ARow[1];
    end);
  if LFound <> 1 then Exit(False);
  PathQuery(ACtx, Format(SQL_DIRECTIVES, [LAsked.Id]),
    procedure(ARow: TArray<string>)
    begin
      if TRegEx.IsMatch(LowerCase(ARow[0]), FOREIGN) then LFound:= 0;
    end);
  var LNames: TList<string>:= TList<string>.Create;
  try
    PathQuery(ACtx, Format(SQL_PARAMETERS, [LAsked.Id]),
      procedure(ARow: TArray<string>)
      begin
        if not LNames.Contains(LowerCase(ARow[0])) then LNames.Add(LowerCase(ARow[0]));
      end);
    LAsked.Position:= LNames.IndexOf(AName);
  finally
    LNames.Free;
  end;
  AAsked:= LAsked;
  Result:= (LFound = 1) and (LAsked.Position >= 0);
end;

{ Every place where the name stands. One place can have several rows; it is bound when one of them is. }
function PlacesOf(const ACtx: TV151ProjectCtx; const AAsked: TAsked): TArray<TPlace>;
var
  LPlaces: TArray<TPlace>;
  LId: Int64;
begin
  LPlaces:= nil;
  LId:= AAsked.Id;
  PathQuery(ACtx, Format(SQL_PLACES, [AAsked.Name]),
    procedure(ARow: TArray<string>)
    begin
      var LLast: Integer:= High(LPlaces);
      if (LLast < 0) or (LPlaces[LLast].Path <> ARow[C_PATH]) or (LPlaces[LLast].Line <> StrToInt(ARow[C_LINE])) or
        (LPlaces[LLast].Col <> StrToInt(ARow[C_COL])) then
      begin
        var LPlace: TPlace:= Default(TPlace);
        LPlace.Path:= ARow[C_PATH];
        LPlace.Line:= StrToInt(ARow[C_LINE]);
        LPlace.Col:= StrToInt(ARow[C_COL]);
        LPlaces:= LPlaces + [LPlace];
        Inc(LLast);
      end;
      var LIsCertain: Boolean:= ARow[C_CONFIDENCE] = CERTAIN;
      { a place without a call link still has the symbol it names; a link that is a guess says nothing }
      var LBound: Int64:= if LIsCertain then StrToInt64(ARow[C_TARGET]) else if ARow[C_CONFIDENCE] = '' then StrToInt64(ARow[C_SYMBOL]) else 0;
      if LIsCertain and (LBound = LId) and (ARow[C_KIND] = KIND_CALL) then LPlaces[LLast].IsCall:= True
      else if (ARow[C_EXTERNAL] <> '') or (LBound <> 0) and (LBound <> LId) then LPlaces[LLast].IsOther:= True;
    end);
  Result:= LPlaces;
end;

{ The identifier that starts at a place; a null node when there is none. }
function IdentifierAt(const ANode: TTSNode; const APlace: TPlace): TTSNode;
begin
  Result:= Default(TTSNode);
  if (Integer(ANode.StartPoint.Row) >= APlace.Line) or (Integer(ANode.EndPoint.Row) < APlace.Line - 1) then Exit;
  if ANode.NodeType = V210_IDENT then
  begin
    if (Integer(ANode.StartPoint.Row) = APlace.Line - 1) and (TAstParseCache.CharCol(APlace.Path, ANode.StartPoint) = APlace.Col) then Result:= ANode;
    Exit;
  end;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
  begin
    Result:= IdentifierAt(ANode.NamedChild(I), APlace);
    if not Result.IsNull then Exit;
  end;
end;

function IsGoodCall(const AUnit: TV210Unit; const APlace: TPlace; const AAsked: TAsked; const AIsGood: TGapArgument): Boolean;
begin
  Result:= False;
  var LParsed: TParsedFile:= TAstParseCache.Get(APlace.Path);
  if LParsed.Tree = nil then Exit;
  var LCtx: TV151FileCtx:= AUnit.Ctx;
  LCtx.Path:= APlace.Path;
  LCtx.FileId:= LCtx.Store.FindFileIdByPath(APlace.Path);
  var LUnit: TV210Unit:= TV210Unit.Create(LCtx, LParsed.Src, LParsed.Tree.RootNode);
  try
    var LName: TTSNode:= IdentifierAt(LUnit.Root, APlace);
    { another name there: the file changed since it was indexed }
    if LName.IsNull or (LUnit.Low(LName) <> LowerCase(AAsked.Name)) then Exit;
    var LArguments: TArray<TTSNode>:= PathArgsOf(LName);
    if AAsked.Position > High(LArguments) then Exit;
    var LText: TGapText:= TGapText.Create(LUnit);
    try
      Result:= AIsGood(LText, V210Unwrap(LArguments[AAsked.Position]));
    finally
      LText.Free;
    end;
  finally
    LUnit.Free;
  end;
end;

function GapCallersAllPass(const AUnit: TV210Unit; const AAt: TTSNode; const AName: string; const AIsGood: TGapArgument): Boolean;
var
  LAsked: TAsked;
begin
  Result:= False;
  var LRoutine: TTSNode:= V210Routine(AAt);
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.FileId = 0) or LRoutine.IsNull or (LRoutine.NodeType <> V210_ROUTINE) then Exit;
  var LBody: string:= AUnit.Low(LRoutine.ChildByField(V210_F_BODY));
  if GapNamed(LBody, '', AName, CHANGED_AFTER) or GapNamed(LBody, CHANGED_BEFORE, AName, '') then Exit;
  var LCtx: TV151ProjectCtx:= TV151ProjectCtx.Make(AUnit.Ctx.Store, nil, Default(TLintConfig), '', nil, '');
  if not Asked(LCtx, AUnit, LRoutine, AName, LAsked) then Exit;
  var LPlaces: TArray<TPlace>:= PlacesOf(LCtx, LAsked);
  for var LPlace: TPlace in LPlaces do
    if not (LPlace.IsCall or LPlace.IsOther) then Exit;
  for var LPlace: TPlace in LPlaces do
    if LPlace.IsCall then
    begin
      if not IsGoodCall(AUnit, LPlace, LAsked, AIsGood) then Exit(False);
      Result:= True;
    end;
end;

end.
