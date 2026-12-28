unit DRagLint.V290.LocalHides;

{ local-hides-unit-level-name: inside the routine the name means the local one, and the variable, constant or function of the unit cannot
  be reached without its unit name. Asked is what the routine can SEE: names its own unit declares above it, and the interface sections of
  the units it uses. A name that exists somewhere else in the project is no finding. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a local name hides a unit-level one.</summary>
  RULE_HIDES_UNIT_NAME = 'local-hides-unit-level-name';

/// <summary>Finds local variables and parameters with the name of a unit-level variable, constant or function without parameters.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per routine and name, on the local declaration. Silent without an index, for a type or a routine with parameters
/// (a use of those cannot be mistaken for the local one), and for a parameter of a routine without a body here.</returns>
function CheckHidesUnitName(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  , DRagLint.V270.Support
  ;

const
  SQL_LOCALS = 'SELECT l.name, l.kind AS lkind, l.start_line, l.start_col, r.name AS routine, r.impl_start_line ' +
    'FROM symbols l JOIN symbols r ON r.id = l.parent_id AND r.impl_start_line > 0 ' +
    'WHERE l.file_id = :p0 AND l.kind IN (''local_var'', ''param'') ORDER BY l.start_line, l.start_col';
  SQL_USED = 'SELECT DISTINCT target_file_id FROM unit_uses WHERE file_id = :p0 AND target_file_id IS NOT NULL';
  { The unary plus: by the index of the files, every file is read once. }
  SQL_UNIT_NAMES = 'SELECT u.id, u.name, u.kind, u.start_line, COALESCE(u.section, '''') AS section ' +
    'FROM symbols u JOIN symbols p ON p.id = u.parent_id AND p.kind IN (''unit'', ''program'') ' +
    'WHERE u.file_id = :p0 AND +u.kind IN (''var'', ''const'', ''function'') AND COALESCE(u.signature, '''') NOT LIKE ''%(%'' ORDER BY u.id';
  MSG_HIDES = '%s %s of %s hides the %s of that name in %s line %d: a use inside the routine means the local one. Give it a name of its own';
  MOST_NAMES = 300000; { some 30 MB; then the kept units start again from nothing }

type
  TUnitName = record
    Id     : Int64;
    Kind   : string;
    Line   : Integer;
    Visible: Boolean; { declared in the interface section }
  end;

  { The unit-level names of the files, each file read once. A join from every local to all symbols of its name visits every `Value` of the
    index for every parameter `Value`: on the RTL that was half of the time of all rules of this group. }
  TUnitNames = class
  strict private
    FStore: Pointer; { compared only: a kept reference would hold the index open after the run }
    FFiles: TObjectDictionary<Int64, TDictionary<string, TArray<TUnitName>>>;
    FCount: Integer;
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    function OfFile(AReader: TIndexReader; AFileId: Int64): TDictionary<string, TArray<TUnitName>>;
    property Store: Pointer read FStore;
  end;

var
  GNames   : TUnitNames; { of the run GNamesRun }
  GNamesRun: Integer;

constructor TUnitNames.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= Pointer(AStore);
  FFiles:= TObjectDictionary<Int64, TDictionary<string, TArray<TUnitName>>>.Create([doOwnsValues]);
end;

destructor TUnitNames.Destroy;
begin
  FFiles.Free;
  inherited Destroy;
end;

{ The names of one file in lower case (ASCII, as NOCASE folds), each with its declarations in the order of their ids. }
function TUnitNames.OfFile(AReader: TIndexReader; AFileId: Int64): TDictionary<string, TArray<TUnitName>>;
begin
  if FFiles.TryGetValue(AFileId, Result) then Exit;
  if FCount > MOST_NAMES then
  begin
    FFiles.Clear;
    FCount:= 0;
  end;
  Result:= TDictionary<string, TArray<TUnitName>>.Create;
  FFiles.Add(AFileId, Result);
  var LRows: TFDQuery:= AReader.Open(SQL_UNIT_NAMES, [AFileId]);
  try
    while not LRows.Eof do
    begin
      var LName: TUnitName;
      LName.Id     := LRows.Fields[0].AsLargeInt;
      LName.Kind   := LRows.Fields[2].AsString;
      LName.Line   := LRows.Fields[3].AsInteger;
      LName.Visible:= LRows.Fields[4].AsString = 'interface';
      var LKey: string:= LowerCase(LRows.Fields[1].AsString);
      var LSame: TArray<TUnitName>:= nil;
      Result.TryGetValue(LKey, LSame);
      Result.AddOrSetValue(LKey, LSame + [LName]);
      Inc(FCount);
      LRows.Next;
    end;
  finally
    LRows.Free;
  end;
end;

{ What the run has read already, or for a check outside of a run an object of its own: AOwned. }
function NamesFor(const AStore: ISymbolStore; out AOwned: Boolean): TUnitNames;
begin
  AOwned:= V151RunGeneration = 0;
  if AOwned then Exit(TUnitNames.Create(AStore));
  if (GNames <> nil) and ((GNamesRun <> V151RunGeneration) or (GNames.Store <> Pointer(AStore))) then FreeAndNil(GNames);
  if GNames = nil then GNames:= TUnitNames.Create(AStore);
  GNamesRun:= V151RunGeneration;
  Result:= GNames;
end;

function CheckHidesUnitName(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.FileId = 0) then Exit;
  var LReader: TIndexReader:= TIndexReader.Create(AUnit.Ctx.Store);
  var LRows  : TFDQuery   := nil;
  var LOwned : Boolean    := False;
  var LNames : TUnitNames := NamesFor(AUnit.Ctx.Store, LOwned);
  try
    if not LReader.Ready then Exit;
    var LUsed: TArray<Int64>:= nil;
    LRows:= LReader.Open(SQL_USED, [AUnit.Ctx.FileId]);
    while not LRows.Eof do
    begin
      LUsed:= LUsed + [LRows.Fields[0].AsLargeInt];
      LRows.Next;
    end;
    FreeAndNil(LRows);

    LRows:= LReader.Open(SQL_LOCALS, [AUnit.Ctx.FileId]);
    var LLast: string:= '';
    while not LRows.Eof do
    begin
      var LLine: Integer:= LRows.Fields[2].AsInteger;
      var LCol : Integer:= LRows.Fields[3].AsInteger;
      var LKey : string := Format('%d|%d', [LLine, LCol]);
      var LName: string := LRows.Fields[0].AsString;
      var LHit : TUnitName:= Default(TUnitName);
      var LFile: Int64  := 0;
      if LKey <> LLast then
      begin
        { this unit first, then the used ones; of several the one with the smallest id }
        var LSame: TArray<TUnitName>;
        if LNames.OfFile(LReader, AUnit.Ctx.FileId).TryGetValue(LowerCase(LName), LSame) then
          for var LOne: TUnitName in LSame do
            if (LHit.Id = 0) and (LOne.Line < LRows.Fields[5].AsInteger) then
            begin
              LHit := LOne;
              LFile:= AUnit.Ctx.FileId;
            end;
        if LHit.Id = 0 then
          for var LTarget: Int64 in LUsed do
            if LNames.OfFile(LReader, LTarget).TryGetValue(LowerCase(LName), LSame) then
              for var LOne: TUnitName in LSame do
                if LOne.Visible and ((LHit.Id = 0) or (LOne.Id < LHit.Id)) then
                begin
                  LHit := LOne;
                  LFile:= LTarget;
                end;
      end;
      if LHit.Id <> 0 then
      begin
        LLast:= LKey;
        var LFinding: TLintFinding:= Default(TLintFinding);
        LFinding.RuleId:= RULE_HIDES_UNIT_NAME;
        LFinding.FileId:= AUnit.Ctx.FileId;
        LFinding.FilePath:= AUnit.Ctx.Path;
        LFinding.StartLine:= LLine;
        LFinding.EndLine:= LLine;
        LFinding.StartCol:= LCol;
        LFinding.EndCol:= LCol + Length(LName);
        LFinding.SymbolName:= LName;
        LFinding.Message:= Format(MSG_HIDES, [if LRows.Fields[1].AsString = 'param' then 'Parameter' else 'Local variable', LName,
          LRows.Fields[4].AsString, LHit.Kind.Replace('var', 'variable').Replace('const', 'constant'),
          if LFile = AUnit.Ctx.FileId then 'this unit,' else ExtractFileName(AUnit.Ctx.Store.GetFilePath(LFile)), LHit.Line]);
        Result:= Result + [LFinding];
      end;
      LRows.Next;
    end;
  finally
    LRows.Free;
    LReader.Free;
    if LOwned then LNames.Free;
  end;
end;

initialization

finalization
  GNames.Free;

end.
