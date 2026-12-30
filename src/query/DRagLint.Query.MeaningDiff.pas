unit DRagLint.Query.MeaningDiff;

/// <summary>What existing code means after a change: two indexes of one code tree are compared use by use, and a use that was there before
/// and now reaches another declaration is a finding, when a new name hides the old one or the uses list decides differently.</summary>
/// <remarks>Reads the answers the indexes hold (project target, or library target when the index was built with the platform library) and
/// guesses nothing: a use without an answer on one side is counted, not reported. Read-only.</remarks>

interface

type
  /// <summary>Why a use has another meaning.</summary>
  TMeaningCause = (
    /// <summary>The name that wins now did not exist before.</summary>
    mcNewName,
    /// <summary>An overload of the same routine that did not exist before takes the call.</summary>
    mcNewOverload,
    /// <summary>The unit of the name that wins now was not in the uses list before.</summary>
    mcAddedUnit,
    /// <summary>Both units were in the uses list, in another order.</summary>
    mcUsesOrder);

  /// <summary>One existing use.</summary>
  TMeaningSite = record
    /// <summary>Full path in the new tree.</summary>
    FilePath: string;
    /// <summary>1-based line in the new tree.</summary>
    Line: Integer;
    /// <summary>1-based column in the new tree.</summary>
    Col: Integer;
    /// <summary>The routine around it; '' at unit level.</summary>
    Routine: string;
  end;

  /// <summary>One name with two meanings and the uses it changes.</summary>
  TMeaningFinding = record
    /// <summary>Why.</summary>
    Cause: TMeaningCause;
    /// <summary>The name as the code writes it.</summary>
    Name: string;
    /// <summary>Full name of what it meant.</summary>
    OldTarget: string;
    /// <summary>Its parameters; '' for a library name.</summary>
    OldSignature: string;
    /// <summary>Full name of what it means now.</summary>
    NewTarget: string;
    /// <summary>Its parameters; '' for a library name.</summary>
    NewSignature: string;
    /// <summary>Where the new meaning is declared; '' for a library name.</summary>
    NewFile: string;
    /// <summary>1-based line of that declaration; 0 for a library name.</summary>
    NewLine: Integer;
    /// <summary>The existing uses, in the order of the source.</summary>
    Sites: TArray<TMeaningSite>;
  end;

  /// <summary>The answer.</summary>
  TMeaningDiff = record
    /// <summary>One entry per name, cause and pair of meanings.</summary>
    Findings: TArray<TMeaningFinding>;
    /// <summary>Units of the new tree whose uses list has another order while no name in them comes from another unit for that reason.</summary>
    OrderOnly: TArray<string>;
    /// <summary>What limits the answer, such as two indexes with different libraries.</summary>
    Warnings: TArray<string>;
    /// <summary>Uses that both trees hold and that were compared.</summary>
    Compared: Integer;
    /// <summary>Uses that reach something new for certain, but whose old meaning no index knows.</summary>
    NotKnown: Integer;
    /// <summary>Uses with another target for a plain reason: the old one was moved, renamed or removed, the class of the object is another one, an
    /// override answers.</summary>
    PlainChanges: Integer;
  end;

const
  /// <summary>The words of the causes in the JSON answer.</summary>
  MEANING_CAUSE_IDS: array[TMeaningCause] of string = ('new-name', 'new-overload', 'unit-added-to-uses', 'uses-order');

/// <summary>Compares two indexes of one code tree.</summary>
/// <param name="pOldDb">Index of the state before.</param>
/// <param name="pNewDb">Index of the state after.</param>
/// <returns>The answer; see TMeaningDiff.</returns>
/// <exception cref="Exception">An index cannot be read.</exception>
/// <remarks>Files are paired by unit name, routines by full name, uses inside a routine by the order of the names, so that lines that moved and lines
/// that were added do not matter.</remarks>
function CompareMeanings(const pOldDb, pNewDb: string): TMeaningDiff;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.Storage.FileMembership;

const
  { more cells than this and the middle part of two very different routines is not compared }
  MAX_ALIGN_CELLS = 16000000;
  OVERRIDE_WORD = 'override';

type
  TTarget = record
    QName: string;
    Signature: string;
    Kind: string;
    Directives: string;
    FilePath: string;
    Line: Integer;
    ParentName: string;
    ParentKind: string;
    ParentHelper: Boolean;
    IsLibrary: Boolean;
    function Known: Boolean;
    function SameAs(const pOther: TTarget): Boolean;
    function IsMember: Boolean;
    function IsLocal: Boolean;
    function OwnerName: string;
  end;

  TUse = record
    Key: string;
    Name: string;
    Receiver: string;
    Routine: string;
    Line: Integer;
    Col: Integer;
    Target: TTarget;
  end;

  TUsedUnit = record
    Name: string;
    Section: string;
  end;

  { One index. Owns its connection and its queries. }
  TSide = class
  strict private
    FConn: TFDConnection;
    FUses: TFDQuery;
    FRefs: TFDQuery;
    FFind: TFDQuery;
    FAncestors: TFDQuery;
    FKnown: TDictionary<string, string>;
    FFiles: TObjectDictionary<string, TList<TPair<Int64, string>>>;
    function NewQuery(const pSql: string): TFDQuery;
    procedure LoadFiles;
  public
    constructor Create(const pDb: string);
    destructor Destroy; override;
    function Meta(const pKey: string): string;
    function PlacesOf(pFileId: Int64): TArray<TUse>;
    function UsedUnits(pFileId: Int64): TArray<TUsedUnit>;
    function Signatures(const pQName: string): string;
    function Declares(const pTarget: TTarget): Boolean;
    function DescendsFrom(const pClass, pAncestor: string): Boolean;
    property Files: TObjectDictionary<string, TList<TPair<Int64, string>>> read FFiles;
  end;

  { The platform libraries an index was built with: read to see whether two names are one type or constant. }
  TLibraryNames = class
  strict private
    FConns: TObjectList<TFDConnection>;
    FText: TDictionary<string, string>;
    function DeclText(const pQName: string): string;
  public
    constructor Create(const pStores: string);
    destructor Destroy; override;
    function SameThing(const pOld, pNew: TTarget): Boolean;
  end;

  TMeaningComparer = class
  strict private
    FOld: TSide;
    FNew: TSide;
    FLibrary: TLibraryNames;
    FIndex: TDictionary<string, Integer>;
    FFindings: TList<TMeaningFinding>;
    FSites: TObjectList<TList<TMeaningSite>>;
    FAnswer: TMeaningDiff;
    procedure Add(pCause: TMeaningCause; const pOld, pNew: TUse; const pPath: string);
    function CauseOf(const pOld, pNew: TUse; const pOldUses, pNewUses: TArray<TUsedUnit>; out pCause: TMeaningCause): Boolean;
    procedure Judge(const pOld, pNew: TUse; const pOldUses, pNewUses: TArray<TUsedUnit>; const pPath: string);
    procedure CompareRoutine(const pOld, pNew: TArray<TUse>; const pOldUses, pNewUses: TArray<TUsedUnit>; const pPath: string);
    procedure CompareFile(pOldId, pNewId: Int64; const pPath: string);
    function PairOf(const pUnit: string; const pNewFile: TPair<Int64, string>; out pOldId: Int64): Boolean;
  public
    constructor Create(const pOldDb, pNewDb: string);
    destructor Destroy; override;
    function Run: TMeaningDiff;
  end;

{ Empty brackets say the same as none. }
function PlainSignature(const pSignature: string): string;
const
  EMPTY = '()';
begin
  Result:= pSignature.Trim;
  if Result.StartsWith(EMPTY) then Result:= Result.Substring(Length(EMPTY)).Trim;
end;

{ How many arguments a call may have. }
procedure ArgumentRange(const pSignature: string; out pLeast, pMost: Integer);
begin
  pLeast:= 0;
  pMost:= 0;
  if not pSignature.StartsWith('(') then Exit;
  var Depth: Integer:= 0;
  var Names: Integer:= 1;
  var InNames: Boolean:= True;
  var HasDefault: Boolean:= False;
  for var Letter: Char in pSignature do
    case Letter of
      '(', '[': Inc(Depth);
      ',': if (Depth = 1) and InNames then Inc(Names);
      ':': InNames:= False;
      '=': HasDefault:= HasDefault or (Depth = 1);
      ';', ')', ']':
        begin
          if (Depth = 1) and (Letter <> ']') then
          begin
            Inc(pMost, Names);
            if not HasDefault then Inc(pLeast, Names);
            Names:= 1;
            InNames:= True;
            HasDefault:= False;
          end;
          if Letter <> ';' then Dec(Depth);
          if Depth = 0 then Exit;
        end;
    end;
end;

{ No call fits both: then its arguments were changed too, so somebody edited the call. }
function CallWasEdited(const pBefore, pAfter: string): Boolean;
begin
  var OldLeast, OldMost, NewLeast, NewMost: Integer;
  ArgumentRange(pBefore, OldLeast, OldMost);
  ArgumentRange(pAfter, NewLeast, NewMost);
  Result:= (NewLeast > OldMost) or (NewMost < OldLeast);
end;

{ TTarget }

function TTarget.Known: Boolean;
begin
  Result:= QName <> '';
end;

function TTarget.SameAs(const pOther: TTarget): Boolean;
begin
  Result:= SameText(QName, pOther.QName) and (IsLibrary or pOther.IsLibrary or SameText(Signature, pOther.Signature));
end;

{ A member of a class, record or interface. The value of an enumeration is a name of its unit. }
function TTarget.IsMember: Boolean;
begin
  Result:= not IsLibrary and MatchText(ParentKind, ['class', 'record', 'interface', 'object', 'helper']);
end;

function TTarget.IsLocal: Boolean;
begin
  Result:= not IsLibrary and not IsMember and not MatchText(ParentKind, ['unit', 'program', 'package', 'library', 'enum', '']);
end;

{ 'Unit.TFoo' of 'Unit.TFoo.Bar' }
function TTarget.OwnerName: string;
begin
  Result:= QName.Substring(0, Max(0, QName.LastIndexOf('.')));
end;

{ TSide }

constructor TSide.Create(const pDb: string);
const
  SQL_USES = 'SELECT unit_name, section FROM unit_uses WHERE file_id = :f ORDER BY id';
  SQL_REFS = 'SELECT r.start_line, r.start_col, r.name_text, COALESCE(r.receiver_text, ''''), COALESCE(r.external_target, ''''), ' +
    'COALESCE(e.qualified_name, ''''), s.qualified_name, COALESCE(s.signature, ''''), s.kind, COALESCE(s.directives, ''''), f.path, s.start_line, ' +
    'COALESCE(p.qualified_name, ''''), COALESCE(p.kind, ''''), COALESCE(p.is_helper, 0), COALESCE(c.confidence, ''certain''), COALESCE(r.external_kind, '''') ' +
    'FROM refs r LEFT JOIN symbols e ON e.id = r.enclosing_symbol_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN files f ON f.id = s.file_id ' +
    'LEFT JOIN symbols p ON p.id = s.parent_id LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'WHERE r.file_id = :f AND COALESCE(r.external_kind, '''') <> ''intrinsic'' ORDER BY r.start_line, r.start_col, r.id';
  SQL_FIND = 'SELECT COALESCE(signature, '''') FROM symbols WHERE qualified_name = :q COLLATE NOCASE';
  SQL_ANCESTORS = 'SELECT a.ancestor_name, s.qualified_name FROM type_ancestors a JOIN symbols c ON c.id = a.symbol_id ' +
    'LEFT JOIN symbols s ON s.id = a.ancestor_symbol_id WHERE c.qualified_name = :q COLLATE NOCASE';
begin
  inherited Create;
  FKnown:= TDictionary<string, string>.Create;
  FFiles:= TObjectDictionary<string, TList<TPair<Int64, string>>>.Create([doOwnsValues]);
  FConn := TFDConnection.Create(nil);
  ConnectReadOnly(FConn, pDb);
  FUses     := NewQuery(SQL_USES);
  FRefs     := NewQuery(SQL_REFS);
  FFind     := NewQuery(SQL_FIND);
  FAncestors:= NewQuery(SQL_ANCESTORS);
  LoadFiles;
end;

destructor TSide.Destroy;
begin
  FAncestors.Free;
  FFind.Free;
  FRefs.Free;
  FUses.Free;
  FConn.Free;
  FFiles.Free;
  FKnown.Free;
  inherited;
end;

function TSide.NewQuery(const pSql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= FConn;
  Result.FetchOptions.Unidirectional:= True;
  Result.SQL.Text:= pSql;
end;

procedure TSide.LoadFiles;
begin
  var Query: TFDQuery:= NewQuery('SELECT id, path FROM files ORDER BY path');
  try
    Query.Open;
    while not Query.Eof do
    begin
      var Path: string:= Query.Fields[1].AsString;
      if MatchText(TPath.GetExtension(Path), ['.pas', '.dpr', '.dpk']) then
      begin
        var Key: string:= TPath.GetFileName(Path).ToLowerInvariant;
        var List: TList<TPair<Int64, string>>;
        if not FFiles.TryGetValue(Key, List) then
        begin
          List:= TList<TPair<Int64, string>>.Create;
          FFiles.Add(Key, List);
        end;
        List.Add(TPair<Int64, string>.Create(Query.Fields[0].AsLargeInt, Path));
      end;
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TSide.Meta(const pKey: string): string;
begin
  var Query: TFDQuery:= NewQuery('SELECT value FROM schema_meta WHERE key = :k');
  try
    Query.ParamByName('k').AsString:= pKey;
    Query.Open;
    Result:= if Query.Eof then '' else Query.Fields[0].AsString;
  finally
    Query.Free;
  end;
end;

{ The uses of a file, one per place and name: the index may hold a place twice (the call and the access to the member), the row with an answer
  counts. }
function TSide.PlacesOf(pFileId: Int64): TArray<TUse>;
begin
  var List: TList<TUse>:= TList<TUse>.Create;
  try
    FRefs.Close;
    FRefs.ParamByName('f').AsLargeInt:= pFileId;
    FRefs.Open;
    while not FRefs.Eof do
    begin
      var Item: TUse:= Default(TUse);
      Item.Line    := FRefs.Fields[0].AsInteger;
      Item.Col     := FRefs.Fields[1].AsInteger;
      Item.Name    := FRefs.Fields[2].AsString;
      Item.Receiver:= FRefs.Fields[3].AsString;
      Item.Routine := FRefs.Fields[5].AsString;
      Item.Key     := (Item.Name + '|' + Item.Receiver).ToLowerInvariant;
      if not FRefs.Fields[6].IsNull and (FRefs.Fields[15].AsString = 'certain') then
      begin
        Item.Target.QName       := FRefs.Fields[6].AsString;
        Item.Target.Signature   := PlainSignature(FRefs.Fields[7].AsString);
        Item.Target.Kind        := FRefs.Fields[8].AsString;
        Item.Target.Directives  := FRefs.Fields[9].AsString;
        Item.Target.FilePath    := FRefs.Fields[10].AsString;
        Item.Target.Line        := FRefs.Fields[11].AsInteger;
        Item.Target.ParentName  := FRefs.Fields[12].AsString;
        Item.Target.ParentKind  := FRefs.Fields[13].AsString;
        Item.Target.ParentHelper:= FRefs.Fields[14].AsInteger <> 0;
      end
      else if FRefs.Fields[4].AsString <> '' then
      begin
        Item.Target.QName    := FRefs.Fields[4].AsString;
        Item.Target.Kind     := FRefs.Fields[16].AsString;
        Item.Target.IsLibrary:= True;
      end;
      var Last: Integer:= List.Count - 1;
      if (Last >= 0) and (List[Last].Line = Item.Line) and (List[Last].Col = Item.Col) and SameText(List[Last].Name, Item.Name) then
      begin
        if not List[Last].Target.Known then List[Last]:= Item;
      end
      else List.Add(Item);
      FRefs.Next;
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

{ In the order in which they win: the last one wins, and the implementation part comes after the interface part. }
function TSide.UsedUnits(pFileId: Int64): TArray<TUsedUnit>;
begin
  Result:= [];
  var Late: TArray<TUsedUnit>:= [];
  FUses.Close;
  FUses.ParamByName('f').AsLargeInt:= pFileId;
  FUses.Open;
  while not FUses.Eof do
  begin
    var Item: TUsedUnit;
    Item.Name   := FUses.Fields[0].AsString;
    Item.Section:= FUses.Fields[1].AsString;
    if SameText(Item.Section, 'implementation') then Late:= Late + [Item]
    else Result:= Result + [Item];
    FUses.Next;
  end;
  Result:= Result + Late;
end;

{ Every signature declared under a full name, each between line feeds; '' when the name is not declared. }
function TSide.Signatures(const pQName: string): string;
begin
  var Key: string:= pQName.ToLowerInvariant;
  if FKnown.TryGetValue(Key, Result) then Exit;
  Result:= '';
  FFind.Close;
  FFind.ParamByName('q').AsString:= pQName;
  FFind.Open;
  while not FFind.Eof do
  begin
    Result:= Result + #10 + PlainSignature(FFind.Fields[0].AsString).ToLowerInvariant + #10;
    FFind.Next;
  end;
  FKnown.Add(Key, Result);
end;

{ A library is the same before and after; a project name is looked up. }
function TSide.Declares(const pTarget: TTarget): Boolean;
begin
  Result:= pTarget.IsLibrary or (Signatures(pTarget.QName) <> '');
end;

{ Whether pAncestor is above pClass. Where the chain leaves the project, a library class (the caller asks with its name) counts as reached. }
function TSide.DescendsFrom(const pClass, pAncestor: string): Boolean;
begin
  Result:= False;
  var Seen: TArray<string>:= [];
  var Open_: TArray<string>:= [pClass];
  while Length(Open_) > 0 do
  begin
    var Current: string:= Open_[0];
    Delete(Open_, 0, 1);
    if MatchText(Current, Seen) then Continue;
    Seen:= Seen + [Current];
    FAncestors.Close;
    FAncestors.ParamByName('q').AsString:= Current;
    FAncestors.Open;
    while not FAncestors.Eof do
    begin
      if FAncestors.Fields[1].IsNull then
      begin
        if Signatures(pAncestor) = '' then Exit(True);
      end
      else if SameText(FAncestors.Fields[1].AsString, pAncestor) then Exit(True)
      else Open_:= Open_ + [FAncestors.Fields[1].AsString];
      FAncestors.Next;
    end;
  end;
end;

{ TLibraryNames }

constructor TLibraryNames.Create(const pStores: string);
begin
  inherited Create;
  FText := TDictionary<string, string>.Create;
  FConns:= TObjectList<TFDConnection>.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pStores);
  try
    if Doc is TJSONArray then
      for var Item: TJSONValue in TJSONArray(Doc) do
      begin
        var Path: string;
        if not Item.TryGetValue<string>('path', Path) or not TFile.Exists(Path) then Continue;
        var Conn: TFDConnection:= TFDConnection.Create(nil);
        FConns.Add(Conn);
        ConnectReadOnly(Conn, Path);
      end;
  finally
    Doc.Free;
  end;
end;

destructor TLibraryNames.Destroy;
begin
  FConns.Free;
  FText.Free;
  inherited;
end;

{ What stands right of the '=' in the declaration of a library type or constant. }
function TLibraryNames.DeclText(const pQName: string): string;
begin
  if FText.TryGetValue(pQName, Result) then Exit;
  Result:= '';
  for var Conn: TFDConnection in FConns do
  begin
    var Query: TFDQuery:= TFDQuery.Create(nil);
    try
      Query.Connection:= Conn;
      Query.SQL.Text:= 'SELECT COALESCE(signature, '''') FROM symbols WHERE qualified_name = :q AND kind IN (''type'', ''const'') ORDER BY id LIMIT 1';
      Query.ParamByName('q').AsString:= pQName;
      Query.Open;
      if not Query.Eof then Result:= Query.Fields[0].AsString.TrimLeft([' ', '=']).Trim;
    finally
      Query.Free;
    end;
    if Result <> '' then Break;
  end;
  FText.Add(pQName, Result);
end;

{ `TColor = System.UITypes.TColor`: another unit, the same type. True also when both declarations name the same source. }
function TLibraryNames.SameThing(const pOld, pNew: TTarget): Boolean;

  function Text(const pTarget: TTarget): string;
  begin
    Result:= if pTarget.IsLibrary then DeclText(pTarget.QName)
      else if MatchText(pTarget.Kind, ['type', 'const']) then pTarget.Signature.TrimLeft([' ', '=']).Trim else '';
  end;

  function Names(const pText: string; const pTarget: TTarget): Boolean;
  begin
    Result:= (pText <> '') and (SameText(pText, pTarget.QName) or EndsText('.' + pText, pTarget.QName));
  end;

begin
  var Before: string:= Text(pOld);
  var After: string:= Text(pNew);
  Result:= Names(Before, pNew) or Names(After, pOld) or ((Before <> '') and SameText(Before, After));
end;

{ ---- the comparison ---- }

{ Position in the list of the unit that declares a full name; -1 when none does. The code may leave out the namespace: SysUtils for System.SysUtils. }
function UnitPlace(const pUnits: TArray<TUsedUnit>; const pQName: string): Integer;
begin
  for var I: Integer:= High(pUnits) downto 0 do
    if StartsText(pUnits[I].Name + '.', pQName) then Exit(I);
  for var I: Integer:= High(pUnits) downto 0 do
    if ContainsText(pQName, '.' + pUnits[I].Name + '.') then Exit(I);
  Result:= -1;
end;

constructor TMeaningComparer.Create(const pOldDb, pNewDb: string);
const
  FINGERPRINT = 'resolver_fingerprint';
  STORES = 'external_stores';
begin
  inherited Create;
  FIndex   := TDictionary<string, Integer>.Create;
  FFindings:= TList<TMeaningFinding>.Create;
  FSites   := TObjectList<TList<TMeaningSite>>.Create;
  FAnswer  := Default(TMeaningDiff);
  FOld:= TSide.Create(pOldDb);
  FNew:= TSide.Create(pNewDb);
  var Libraries: string:= FNew.Meta(STORES);
  FLibrary:= TLibraryNames.Create(Libraries);
  if FOld.Meta(FINGERPRINT) <> FNew.Meta(FINGERPRINT) then
    FAnswer.Warnings:= FAnswer.Warnings + ['the two indexes were made by different versions of drag-lint; some differences may come from that. Make both with this version.'];
  if FOld.Meta(STORES) <> Libraries then
    FAnswer.Warnings:= FAnswer.Warnings + ['the two indexes were made with different library indexes; a name of the library may be known on one side only.'];
  if Libraries.Replace('[]', '') = '' then
    FAnswer.Warnings:= FAnswer.Warnings + ['the new index was made without a library index; a new name that hides one of the library is only counted as "not known".'];
end;

destructor TMeaningComparer.Destroy;
begin
  FLibrary.Free;
  FNew.Free;
  FOld.Free;
  FSites.Free;
  FFindings.Free;
  FIndex.Free;
  inherited;
end;

procedure TMeaningComparer.Add(pCause: TMeaningCause; const pOld, pNew: TUse; const pPath: string);
begin
  var Key: string:= string.Join('|', [Ord(pCause).ToString, pOld.Target.QName, pOld.Target.Signature, pNew.Target.QName, pNew.Target.Signature]).ToLowerInvariant;
  var At: Integer;
  if not FIndex.TryGetValue(Key, At) then
  begin
    var Item: TMeaningFinding:= Default(TMeaningFinding);
    Item.Cause       := pCause;
    Item.Name        := pNew.Name;
    Item.OldTarget   := pOld.Target.QName;
    Item.OldSignature:= pOld.Target.Signature;
    Item.NewTarget   := pNew.Target.QName;
    Item.NewSignature:= pNew.Target.Signature;
    Item.NewFile     := pNew.Target.FilePath;
    Item.NewLine     := pNew.Target.Line;
    At:= FFindings.Add(Item);
    FSites.Add(TList<TMeaningSite>.Create);
    FIndex.Add(Key, At);
  end;
  var Site: TMeaningSite;
  Site.FilePath:= pPath;
  Site.Line    := pNew.Line;
  Site.Col     := pNew.Col;
  Site.Routine := pNew.Routine;
  FSites[At].Add(Site);
end;

{ The cause of a changed target, or False for a plain change that hides nothing. }
function TMeaningComparer.CauseOf(const pOld, pNew: TUse; const pOldUses, pNewUses: TArray<TUsedUnit>; out pCause: TMeaningCause): Boolean;
begin
  Result:= False;
  var Before: TTarget:= pOld.Target;
  var After: TTarget:= pNew.Target;
  if After.IsLocal or Before.IsLocal or not FNew.Declares(Before) then Exit;

  if SameText(Before.QName, After.QName) then
  begin
    { both overloads exist now, and the one that is called did not exist: a changed signature is no new overload }
    pCause:= mcNewOverload;
    if CallWasEdited(Before.Signature, After.Signature) then Exit;
    Exit(FNew.Signatures(Before.QName).Contains(#10 + Before.Signature.ToLowerInvariant + #10)
      and not FOld.Signatures(After.QName).Contains(#10 + After.Signature.ToLowerInvariant + #10));
  end;

  if not FOld.Declares(After) then
  begin
    pCause:= mcNewName;
    if not After.IsMember then Exit(not After.QName.EndsWith('.Create', True) and (pOld.Receiver = ''));
    { an override answers where its ancestor did; a property that only moves to another visibility is the same property }
    if ContainsText(After.Directives, OVERRIDE_WORD) or ((After.Kind = 'property') and (After.Signature = '')) then Exit;
    if FOld.Signatures(After.ParentName) = '' then Exit;
    if After.ParentHelper then Exit(True);
    if (pNew.Receiver = '') and (Before.IsLibrary or not Before.IsMember) then Exit(True);
    Exit(FNew.DescendsFrom(After.ParentName, Before.OwnerName));
  end;

  { two old names: only the uses list can have decided, and only for a name that stands alone }
  if (pNew.Receiver <> '') or After.IsMember or Before.IsMember then Exit;
  var OldBefore: Integer:= UnitPlace(pOldUses, Before.QName);
  var NewBefore: Integer:= UnitPlace(pNewUses, Before.QName);
  var OldAfter: Integer:= UnitPlace(pOldUses, After.QName);
  var NewAfter: Integer:= UnitPlace(pNewUses, After.QName);
  if (OldBefore < 0) or (NewBefore < 0) or (NewAfter < 0) then Exit;
  pCause:= if OldAfter < 0 then mcAddedUnit else mcUsesOrder;
  Result:= (NewAfter > NewBefore) and ((OldAfter < 0) or (OldAfter < OldBefore));
end;

procedure TMeaningComparer.Judge(const pOld, pNew: TUse; const pOldUses, pNewUses: TArray<TUsedUnit>; const pPath: string);
begin
  Inc(FAnswer.Compared);
  if not pNew.Target.Known then Exit;
  if not pOld.Target.Known then
  begin
    if not pNew.Target.IsLocal and not FOld.Declares(pNew.Target) then Inc(FAnswer.NotKnown);
    Exit;
  end;
  if pOld.Target.SameAs(pNew.Target) then Exit;
  var Cause: TMeaningCause;
  if CauseOf(pOld, pNew, pOldUses, pNewUses, Cause) and not FLibrary.SameThing(pOld.Target, pNew.Target) then Add(Cause, pOld, pNew, pPath)
  else Inc(FAnswer.PlainChanges);
end;

{ Pairs the uses of one routine by the longest common sequence of their names. }
procedure TMeaningComparer.CompareRoutine(const pOld, pNew: TArray<TUse>; const pOldUses, pNewUses: TArray<TUsedUnit>; const pPath: string);
begin
  var First: Integer:= 0;
  while (First < Length(pOld)) and (First < Length(pNew)) and (pOld[First].Key = pNew[First].Key) do
  begin
    Judge(pOld[First], pNew[First], pOldUses, pNewUses, pPath);
    Inc(First);
  end;
  var OldEnd: Integer:= High(pOld);
  var NewEnd: Integer:= High(pNew);
  while (OldEnd >= First) and (NewEnd >= First) and (pOld[OldEnd].Key = pNew[NewEnd].Key) do
  begin
    Judge(pOld[OldEnd], pNew[NewEnd], pOldUses, pNewUses, pPath);
    Dec(OldEnd);
    Dec(NewEnd);
  end;
  var Rows: Integer:= OldEnd - First + 1;
  var Cols: Integer:= NewEnd - First + 1;
  if (Rows <= 0) or (Cols <= 0) or (Int64(Rows) * Cols > MAX_ALIGN_CELLS) then Exit;
  var Lengths: TArray<TArray<Integer>>;
  SetLength(Lengths, Rows + 1, Cols + 1);
  for var I: Integer:= Rows - 1 downto 0 do
    for var J: Integer:= Cols - 1 downto 0 do
      Lengths[I][J]:= if pOld[First + I].Key = pNew[First + J].Key then Lengths[I + 1][J + 1] + 1 else Max(Lengths[I + 1][J], Lengths[I][J + 1]);
  var Row: Integer:= 0;
  var Col: Integer:= 0;
  while (Row < Rows) and (Col < Cols) do
    if pOld[First + Row].Key = pNew[First + Col].Key then
    begin
      Judge(pOld[First + Row], pNew[First + Col], pOldUses, pNewUses, pPath);
      Inc(Row);
      Inc(Col);
    end
    else if Lengths[Row + 1][Col] >= Lengths[Row][Col + 1] then Inc(Row)
    else Inc(Col);
end;

{ Whether the units that both lists hold stand in another order. }
function OrderChanged(const pOld, pNew: TArray<TUsedUnit>): Boolean;

  function Common(const pList, pOther: TArray<TUsedUnit>): string;
  begin
    Result:= '';
    for var Item: TUsedUnit in pList do
      for var Other: TUsedUnit in pOther do
        if SameText(Item.Name, Other.Name) then
        begin
          Result:= Result + Item.Name.ToLowerInvariant + ',';
          Break;
        end;
  end;

begin
  Result:= Common(pOld, pNew) <> Common(pNew, pOld);
end;

procedure TMeaningComparer.CompareFile(pOldId, pNewId: Int64; const pPath: string);

  function ByRoutine(const pUses: TArray<TUse>): TObjectDictionary<string, TList<TUse>>;
  begin
    Result:= TObjectDictionary<string, TList<TUse>>.Create([doOwnsValues]);
    for var Item: TUse in pUses do
    begin
      var List: TList<TUse>;
      var Key: string:= Item.Routine.ToLowerInvariant;
      if not Result.TryGetValue(Key, List) then
      begin
        List:= TList<TUse>.Create;
        Result.Add(Key, List);
      end;
      List.Add(Item);
    end;
  end;

  function OrderSites: Integer;
  begin
    Result:= 0;
    for var I: Integer:= 0 to FFindings.Count - 1 do
      if FFindings[I].Cause = mcUsesOrder then Inc(Result, FSites[I].Count);
  end;

begin
  var OldUses: TArray<TUsedUnit>:= FOld.UsedUnits(pOldId);
  var NewUses: TArray<TUsedUnit>:= FNew.UsedUnits(pNewId);
  var Before: Integer:= OrderSites;
  var OldGroups: TObjectDictionary<string, TList<TUse>>:= ByRoutine(FOld.PlacesOf(pOldId));
  var NewGroups: TObjectDictionary<string, TList<TUse>>:= nil;
  try
    NewGroups:= ByRoutine(FNew.PlacesOf(pNewId));
    for var Pair: TPair<string, TList<TUse>> in NewGroups do
    begin
      var OldList: TList<TUse>;
      if OldGroups.TryGetValue(Pair.Key, OldList) then CompareRoutine(OldList.ToArray, Pair.Value.ToArray, OldUses, NewUses, pPath);
    end;
  finally
    NewGroups.Free;
    OldGroups.Free;
  end;
  if (OrderSites = Before) and OrderChanged(OldUses, NewUses) then FAnswer.OrderOnly:= FAnswer.OrderOnly + [pPath];
end;

{ The file of the same name in the old tree; of several, the only one whose path agrees with the new one for the most folders from the end. }
function TMeaningComparer.PairOf(const pUnit: string; const pNewFile: TPair<Int64, string>; out pOldId: Int64): Boolean;

  function Agreement(const pLeft, pRight: string): Integer;
  begin
    Result:= 0;
    var Left: TArray<string>:= pLeft.ToLowerInvariant.Split(['\', '/']);
    var Right: TArray<string>:= pRight.ToLowerInvariant.Split(['\', '/']);
    while (Result < Length(Left)) and (Result < Length(Right)) and (Left[High(Left) - Result] = Right[High(Right) - Result]) do Inc(Result);
  end;

begin
  pOldId:= 0;
  var OldFiles: TList<TPair<Int64, string>>;
  if not FOld.Files.TryGetValue(pUnit, OldFiles) then Exit(False);
  var Best: Integer:= 0;
  for var Item: TPair<Int64, string> in OldFiles do
  begin
    var Score: Integer:= Agreement(Item.Value, pNewFile.Value);
    if Score > Best then
    begin
      Best:= Score;
      pOldId:= Item.Key;
    end
    else if Score = Best then pOldId:= 0;
  end;
  Result:= pOldId <> 0;
end;

function TMeaningComparer.Run: TMeaningDiff;
begin
  var Names: TArray<string>:= FNew.Files.Keys.ToArray;
  TArray.Sort<string>(Names);
  for var Name: string in Names do
  begin
    var Taken: TArray<Int64>:= [];
    for var NewFile: TPair<Int64, string> in FNew.Files[Name] do
    begin
      var OldId: Int64;
      if not PairOf(Name, NewFile, OldId) or TArray.Contains<Int64>(Taken, OldId) then Continue;
      Taken:= Taken + [OldId];
      CompareFile(OldId, NewFile.Key, NewFile.Value);
    end;
  end;
  for var I: Integer:= 0 to FFindings.Count - 1 do
  begin
    var Item: TMeaningFinding:= FFindings[I];
    FSites[I].Sort(TComparer<TMeaningSite>.Construct(
      function(const pLeft, pRight: TMeaningSite): Integer
      begin
        Result:= CompareText(pLeft.FilePath, pRight.FilePath);
        if Result = 0 then Result:= CompareValue(pLeft.Line, pRight.Line);
        if Result = 0 then Result:= CompareValue(pLeft.Col, pRight.Col);
      end));
    Item.Sites:= FSites[I].ToArray;
    FFindings[I]:= Item;
  end;
  FAnswer.Findings:= FFindings.ToArray;
  TArray.Sort<TMeaningFinding>(FAnswer.Findings, TComparer<TMeaningFinding>.Construct(
    function(const pLeft, pRight: TMeaningFinding): Integer
    begin
      Result:= CompareValue(Ord(pLeft.Cause), Ord(pRight.Cause));
      if Result = 0 then Result:= CompareText(pLeft.NewTarget + #1 + pLeft.NewSignature + #1 + pLeft.OldTarget + #1 + pLeft.OldSignature,
        pRight.NewTarget + #1 + pRight.NewSignature + #1 + pRight.OldTarget + #1 + pRight.OldSignature);
    end));
  Result:= FAnswer;
end;

function CompareMeanings(const pOldDb, pNewDb: string): TMeaningDiff;
begin
  var Comparer: TMeaningComparer:= TMeaningComparer.Create(pOldDb, pNewDb);
  try
    Result:= Comparer.Run;
  finally
    Comparer.Free;
  end;
end;

end.
