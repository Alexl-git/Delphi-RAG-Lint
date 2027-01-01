unit DRagLint.Diagnostics.LeakProof;

{ The proof behind the rule object-leak: the object is made here, and nobody else can come to own it.

  The escape lattice (TEscape) answers "is there a path on which the object stays open". That is a question about paths
  the program may never take, and about half of its answers were wrong. This unit asks the two questions whose answer does
  not depend on a condition:

    1. nothing that can run after the creation frees the object, stores it, returns it or hands it over;
    2. there is a way out of the routine to which EVERY path brings the object unhandled.

  Each use of the variable has to be understood for that: a member that is called must keep the object too, so the source
  of the member, of the constructor and of the class are read. What cannot be read is no proof.

  2.10: the well-known classes of the RTL and the VCL (TKnownClasses) need no source and no library index. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.Flow.Lattices;

type
  /// <summary>How code uses a member of an object: it calls it, reads it as a value or writes to it.</summary>
  TMemberUse = (muCall, muRead, muWrite);

  /// <summary>The classes of the RTL and the VCL that every Delphi version has, for a run without a library index or with one
  /// whose sources are not on this disk.</summary>
  /// <remarks>Hand-written facts, no substitute for the index: a class that is missing here is unknown, not absent.</remarks>
  TKnownClasses = class
  public
    /// <summary>The known class a type name means in a file.</summary>
    /// <param name="AStore">Index the file is in; its uses clause has to name the unit of the class.</param>
    /// <param name="AFileId">The file that names the type.</param>
    /// <param name="AName">Bare class name, without type arguments.</param>
    /// <param name="AArity">Number of type arguments; -1 for any.</param>
    /// <returns>The name as listed, '' when it is not a known class there.</returns>
    class function Find(const AStore: ISymbolStore; AFileId: Int64; const AName: string; AArity: Integer = -1): string; overload; static;
    /// <summary>The known class a type name means in a file that no index holds.</summary>
    /// <param name="AUses">The units of its uses clauses, with or without their scope.</param>
    /// <param name="AName">Bare class name, without type arguments.</param>
    /// <param name="AArity">Number of type arguments; -1 for any.</param>
    /// <returns>The name as listed, '' when it is not a known class there.</returns>
    class function Find(const AUses: TArray<string>; const AName: string; AArity: Integer): string; overload; static;
    /// <summary>True for a component: whoever is passed to its constructor owns it.</summary>
    /// <param name="AName">What Find returned.</param>
    /// <returns>False for any other class and for ''.</returns>
    class function IsComponent(const AName: string): Boolean; static;
    /// <summary>True when another known class descends from this one.</summary>
    /// <param name="AName">What Find returned.</param>
    /// <returns>False for a class that none of the list descends from, and for ''.</returns>
    class function IsBase(const AName: string): Boolean; static;
    /// <summary>True when using this member neither frees the object nor gives anybody a reference to it.</summary>
    /// <param name="AName">What Find returned.</param>
    /// <param name="AMember">Name of the member.</param>
    /// <returns>For a component only the members listed as harmless: Parent, Show or Release hand it over.</returns>
    class function MemberKeeps(const AName, AMember: string): Boolean; static;
  end;

  /// <summary>Answers from the sources of a class whether an object of it stays in the care of the code that made it.</summary>
  /// <remarks>Both indexes are read only. Answers are kept per class and member; one instance serves one unit. Not
  /// thread-safe.</remarks>
  TObjectCare = class
  strict private type
    TClassRef = record
      Store: ISymbolStore;
      Sym  : TSymbol;
    end;
    TChain = record
      Links   : TArray<TClassRef>;
      Complete: Boolean; { every ancestor up to TObject was found }
      Known   : string;  { the TKnownClasses entry the chain ends with, '' for none }
    end;
  strict private
    FStore   : ISymbolStore;
    FLibStore: ISymbolStore;
    FFileId  : Int64;
    FChains  : TDictionary<string, TArray<TChain>>;
    FTexts   : TDictionary<string, string>;
    FMembers : TDictionary<string, Boolean>;
    FVisited : TDictionary<string, Boolean>; { the methods BodyKeeps has read for the question it is answering }
    FSelfEnds: TDictionary<string, Boolean>;
    FNilOwner: Boolean; { the constructor being read got nil as its first argument }
    FEndsSelf: TRegEx;  { ENDS_SELF }
    FHarmless: TRegEx;  { HARMLESS_SELF }
    FSelfWord: TRegEx;
    FProps   : TDictionary<string, string>; { the routine behind a property, see RoutineBehind }
    FOwnWord : TRegEx;  { group 1: a name without a receiver, group 2: it is assigned }
    FBySelf  : TRegEx;  { Self. before a member }
    FOwnCall : TRegEx;  { a call without a receiver: group 1 inherited, group 2 the name }
    FHeadName: TRegEx;  { group 1: the method name in its heading }
    FFirstParam: TRegEx; { group 1: the first parameter in the heading of a method }
    FNotCalled: TRegEx; { directives of a method that runs without the owner calling it }
    FBySender: TRegEx;  { parameters of an event handler }
    FUses    : TArray<string>; { without an index: the units the source uses }
    FOwnNames: TArray<string>; { without an index: what the source declares with `Name =` }
    FHelpers : Boolean;        { without an index: the source declares a helper }
    function ChainsOf(const ATypeName: string): TArray<TChain>;
    function ChainFrom(const AStore: ISymbolStore; const ASym: TSymbol): TChain;
    function TextOf(const AClass: TClassRef): string;
    function IsReadable(const ASym: TSymbol): Boolean;
    function BodiesOf(const AClass: TClassRef; const AMethod: string): TArray<string>;
    class function MemberAt(const AChain: TChain; const AName: string; AFrom: Integer; out AIndex: Integer): TSymbol; static;
    function LetsGoOfSelf(const AChain: TChain; const ABody: string): Boolean;
    function RoutineBehind(const AChain: TChain; const AName: string; AWrites: Boolean; out ALink: Integer): string;
    function Accessor(const AChain: TChain; const AName: string; AFrom: Integer; const AWord: string): string;
    function BodyKeeps(const AChain: TChain; const AMethod: string; AFrom, ADepth: Integer): Boolean;
    function WithoutInnerUse(const AChain: TChain; const ABody: string): string;
    function KeepsIn(const AChain: TChain; const AMember: string; AUse: TMemberUse): Boolean;
    function HelperHas(const AMember: string): Boolean;
    function EndsItself(const AClass: TClassRef): Boolean;
  public
    /// <param name="AStore">Index of the project; must not be nil.</param>
    /// <param name="ALibStore">Index of the platform library; nil when there is none.</param>
    /// <param name="AFileId">The unit being checked, scope of the type names.</param>
    constructor Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64);
    /// <summary>For a unit that no index holds: only TKnownClasses are known, and none whose name the unit declares itself.</summary>
    /// <param name="ASource">Text of the unit being checked.</param>
    constructor CreateForSource(const ASource: string);
    /// <summary>The TKnownClasses entry a type name means here when there is no index.</summary>
    /// <param name="ATypeName">Class name as written.</param>
    /// <returns>'' for any other class.</returns>
    function KnownWithoutIndex(const ATypeName: string): string;
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>True when the maker of a new object of this class has to free it: the class and all its ancestors are
    /// known, no constructor named ACtor hands Self to anybody, and no method of the class ends the object by itself.</summary>
    /// <param name="ATypeName">Class name as written at the constructor call.</param>
    /// <param name="ACtor">Name of the constructor.</param>
    /// <param name="ANilOwner">True when the first argument of the constructor is nil: a component made that way has no owner.</param>
    /// <returns>False when the class is unknown, or its source cannot be read and it is none of TKnownClasses.</returns>
    function MakerMustFree(const ATypeName, ACtor: string; ANilOwner: Boolean = False): Boolean;
    /// <summary>True when using this member neither frees the object nor gives anybody a reference to it.</summary>
    /// <param name="ATypeName">Class the object was made as.</param>
    /// <param name="AMember">Name of the member.</param>
    /// <param name="AUse">Called, read or written.</param>
    /// <returns>False when the member is unknown.</returns>
    function MemberKeeps(const ATypeName, AMember: string; AUse: TMemberUse): Boolean;
  end;

  /// <summary>What LeakProof found.</summary>
  TLeakProof = (
    /// <summary>No proof; the object may well be handled.</summary>
    lpNone,
    /// <summary>Nothing after the creation handles the object.</summary>
    lpNever,
    /// <summary>Every path to one way out of the routine brings the object unhandled.</summary>
    lpWayOut);

/// <summary>Proves that the object made by a constructor call in this routine is lost.</summary>
/// <param name="ACfg">Flow graph of the routine, predecessors computed.</param>
/// <param name="AVars">Variables of the routine.</param>
/// <param name="AIdx">Slot of the local that takes the object.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="ACare">Knowledge about the classes; must not be nil.</param>
/// <param name="AOwns">Tells whether a routine keeps an argument; may be nil, then every argument is handed over.</param>
/// <param name="ALine">Line of the creation, or for lpWayOut the last line before the way out.</param>
/// <returns>lpNone when there is no proof.</returns>
/// <remarks>A mention of the variable outside the flow graph (nested routine, assembler, code that does not parse) is no
/// proof. The exception that leaves a routine from the middle of a statement is not a way out here.</remarks>
function LeakProof(ACfg: TCfg; AVars: TRoutineVarTable; AIdx: Integer; const ASrc: TBytes; ACare: TObjectCare;
  const AOwns: TCallArgOwns; out ALine: Integer): TLeakProof;

/// <summary>True when code of a file can name what a unit declares: it is the file's own unit, System, or in its uses clause,
/// there with or without the scope (`Classes` for System.Classes).</summary>
/// <param name="AStore">Index the file is in.</param>
/// <param name="AFileId">The file that names the type.</param>
/// <param name="AUnitPath">Source path of the unit that declares it.</param>
/// <returns>False also when the uses clause is not known.</returns>
function UnitIsSeen(const AStore: ISymbolStore; AFileId: Int64; const AUnitPath: string): Boolean;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils,
  TreeSitter,
  DRagLint.Core.Encoding;

const
  { `Self` used without letting go of it: a member of Self, a comparison, the sender of an event, the copy protocol of
    TPersistent }
  HARMLESS_SELF = '\bAssignTo\s*\(\s*Self\s*\)|\bSelf\s*\.|(?:<>|(?<!:)=)\s*Self\b|\bSelf\s*(?:<>|=)|\bF?On\w+\s*\(\s*Self\b|\bSelf\s+is\b|\bClassType\b'
    { an exception that names the object; a listener that is told when the object goes }
    + '|\braise\b[^;]*;|\b(?:Remove)?FreeNotification\s*\(\s*Self\s*\)';
  ENDS_SELF = '(?<![.\w])(?<!inherited )(?:Free|Release|Destroy|DisposeOf)\s*(?:;|\(\s*\)|\s(?:end|else|until)\b)|\bSelf\s*\.\s*(?:Free|Release|Destroy|DisposeOf)\b'
    + '|\bFreeAndNil\s*\(\s*Self\b|\bcaFree\b|\bFreeOnTerminate\s*:=|\bCM_RELEASE\b';
  OPTS: TRegExOptions = [roIgnoreCase, roMultiLine];
  ROUTINES = [skMethod, skConstructor, skProcedure, skFunction];


{ Pascal text without comments and string literals, so that a word found in it is code. }
function CodeOnly(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '''(?:[^''\r\n]|'''')*''|\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*', ' ');
end;

{ The text of a group; '' when there was no match or the group took no part in it. }
function GroupText(const AMatch: TMatch; AGroup: Integer): string;
begin
  Result := if AMatch.Success and (AGroup < AMatch.Groups.Count) then AMatch.Groups[AGroup].Value else '';
end;

function NodeStr(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result := if N.IsNull then '' else TEncoding.UTF8.GetString(ASrc, Integer(N.StartByte), Integer(N.EndByte - N.StartByte));
end;

function UnitIsSeen(const AStore: ISymbolStore; AFileId: Int64; const AUnitPath: string): Boolean;
begin
  var UnitName: string := ChangeFileExt(ExtractFileName(AUnitPath), '');
  if MatchText(UnitName, ['System', 'SysInit']) or SameText(AUnitPath, AStore.GetFilePath(AFileId)) then Exit(True);
  for var Used: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do
    if SameText(Used.UnitName, UnitName) or EndsText('.' + Used.UnitName, UnitName) then Exit(True);
  Result := False;
end;

function ClassKey(const AClass: TSymbol; const AStore: ISymbolStore): string;
begin
  Result := AStore.GetFilePath(AClass.FileId) + '#' + LowerCase(AClass.Name);
end;

{ ----- TKnownClasses ----- }

type
  TKnownClass = record
    Name     : string;
    Arity    : Integer;
    UnitName : string; { with its scope; the uses clause may leave the scope out }
    Component: Boolean;
  end;

const
  { Left out on purpose: TThread (FreeOnTerminate), what is reference counted, TStringBuilder (its methods return Self),
    collection items (the collection owns them). }
  KNOWN_CLASSES: array[0..61] of TKnownClass = (
    (Name: 'TStringList'         ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TList'               ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TThreadList'         ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TBits'               ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TMemoryStream'       ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TFileStream'         ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'THandleStream'       ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TStringStream'       ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TBytesStream'        ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TResourceStream'     ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TReader'             ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TWriter'             ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TParser'             ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TStreamReader'       ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TStreamWriter'       ; Arity: 0; UnitName: 'System.Classes'             ; Component: False),
    (Name: 'TObjectList'         ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TComponentList'      ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TClassList'          ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TStack'              ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TQueue'              ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TObjectStack'        ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TObjectQueue'        ; Arity: 0; UnitName: 'System.Contnrs'             ; Component: False),
    (Name: 'TIniFile'            ; Arity: 0; UnitName: 'System.IniFiles'            ; Component: False),
    (Name: 'TMemIniFile'         ; Arity: 0; UnitName: 'System.IniFiles'            ; Component: False),
    (Name: 'TRegistry'           ; Arity: 0; UnitName: 'System.Win.Registry'        ; Component: False),
    (Name: 'TRegIniFile'         ; Arity: 0; UnitName: 'System.Win.Registry'        ; Component: False),
    (Name: 'TRegistryIniFile'    ; Arity: 0; UnitName: 'System.Win.Registry'        ; Component: False),
    (Name: 'TCriticalSection'    ; Arity: 0; UnitName: 'System.SyncObjs'            ; Component: False),
    (Name: 'TEvent'              ; Arity: 0; UnitName: 'System.SyncObjs'            ; Component: False),
    (Name: 'TSimpleEvent'        ; Arity: 0; UnitName: 'System.SyncObjs'            ; Component: False),
    (Name: 'TMutex'              ; Arity: 0; UnitName: 'System.SyncObjs'            ; Component: False),
    (Name: 'TSemaphore'          ; Arity: 0; UnitName: 'System.SyncObjs'            ; Component: False),
    (Name: 'TList'               ; Arity: 1; UnitName: 'System.Generics.Collections'; Component: False),
    (Name: 'TObjectList'         ; Arity: 1; UnitName: 'System.Generics.Collections'; Component: False),
    (Name: 'TQueue'              ; Arity: 1; UnitName: 'System.Generics.Collections'; Component: False),
    (Name: 'TStack'              ; Arity: 1; UnitName: 'System.Generics.Collections'; Component: False),
    (Name: 'TDictionary'         ; Arity: 2; UnitName: 'System.Generics.Collections'; Component: False),
    (Name: 'TObjectDictionary'   ; Arity: 2; UnitName: 'System.Generics.Collections'; Component: False),
    (Name: 'TBitmap'             ; Arity: 0; UnitName: 'Vcl.Graphics'               ; Component: False),
    (Name: 'TIcon'               ; Arity: 0; UnitName: 'Vcl.Graphics'               ; Component: False),
    (Name: 'TPicture'            ; Arity: 0; UnitName: 'Vcl.Graphics'               ; Component: False),
    (Name: 'TFont'               ; Arity: 0; UnitName: 'Vcl.Graphics'               ; Component: False),
    (Name: 'TComponent'          ; Arity: 0; UnitName: 'System.Classes'             ; Component: True),
    (Name: 'TDataModule'         ; Arity: 0; UnitName: 'System.Classes'             ; Component: True),
    (Name: 'TControl'            ; Arity: 0; UnitName: 'Vcl.Controls'               ; Component: True),
    (Name: 'TScrollingWinControl'; Arity: 0; UnitName: 'Vcl.Forms'                  ; Component: True),
    (Name: 'TCustomForm'         ; Arity: 0; UnitName: 'Vcl.Forms'                  ; Component: True),
    (Name: 'TCustomPanel'        ; Arity: 0; UnitName: 'Vcl.ExtCtrls'               ; Component: True),
    (Name: 'TCustomEdit'         ; Arity: 0; UnitName: 'Vcl.StdCtrls'               ; Component: True),
    (Name: 'TForm'               ; Arity: 0; UnitName: 'Vcl.Forms'                  ; Component: True),
    (Name: 'TFrame'              ; Arity: 0; UnitName: 'Vcl.Forms'                  ; Component: True),
    (Name: 'TWinControl'         ; Arity: 0; UnitName: 'Vcl.Controls'               ; Component: True),
    (Name: 'TCustomControl'      ; Arity: 0; UnitName: 'Vcl.Controls'               ; Component: True),
    (Name: 'TGraphicControl'     ; Arity: 0; UnitName: 'Vcl.Controls'               ; Component: True),
    (Name: 'TButton'             ; Arity: 0; UnitName: 'Vcl.StdCtrls'               ; Component: True),
    (Name: 'TLabel'              ; Arity: 0; UnitName: 'Vcl.StdCtrls'               ; Component: True),
    (Name: 'TEdit'               ; Arity: 0; UnitName: 'Vcl.StdCtrls'               ; Component: True),
    (Name: 'TMemo'               ; Arity: 0; UnitName: 'Vcl.StdCtrls'               ; Component: True),
    (Name: 'TPanel'              ; Arity: 0; UnitName: 'Vcl.ExtCtrls'               ; Component: True),
    (Name: 'TTimer'              ; Arity: 0; UnitName: 'Vcl.ExtCtrls'               ; Component: True),
    (Name: 'TOpenDialog'         ; Arity: 0; UnitName: 'Vcl.Dialogs'                ; Component: True),
    (Name: 'TSaveDialog'         ; Arity: 0; UnitName: 'Vcl.Dialogs'                ; Component: True));

  KNOWN_BASES: array[0..20] of string = ('TList', 'TObjectList', 'TStack', 'TQueue', 'TStringList', 'TMemoryStream', 'TBytesStream', 'THandleStream',
    'TRegistry', 'TRegIniFile', 'TEvent', 'TDictionary', 'TComponent', 'TControl', 'TWinControl', 'TCustomControl', 'TGraphicControl',
    'TScrollingWinControl', 'TCustomForm', 'TCustomPanel', 'TCustomEdit');

  KEEPING_MEMBERS: array[0..15] of string = ('ShowModal', 'Execute', 'Caption', 'Name', 'Tag', 'Left', 'Top', 'Width', 'Height', 'Enabled',
    'Visible', 'FileName', 'Filter', 'Title', 'InitialDir', 'DefaultExt');

class function TKnownClasses.Find(const AStore: ISymbolStore; AFileId: Int64; const AName: string; AArity: Integer): string;
begin
  Result := '';
  if AStore = nil then Exit;
  for var Known: TKnownClass in KNOWN_CLASSES do
    if SameText(Known.Name, AName) and ((AArity < 0) or (AArity = Known.Arity)) and UnitIsSeen(AStore, AFileId, Known.UnitName + '.pas') then
      Exit(Known.Name);
end;

class function TKnownClasses.Find(const AUses: TArray<string>; const AName: string; AArity: Integer): string;
begin
  for var Known: TKnownClass in KNOWN_CLASSES do
    if SameText(Known.Name, AName) and ((AArity < 0) or (AArity = Known.Arity)) then
      for var Used: string in AUses do
        if SameText(Used, Known.UnitName) or EndsText('.' + Used, Known.UnitName) then Exit(Known.Name);
  Result := '';
end;

class function TKnownClasses.IsComponent(const AName: string): Boolean;
begin
  Result := False;
  for var Known: TKnownClass in KNOWN_CLASSES do
    if Known.Component and SameText(Known.Name, AName) then Exit(True);
end;

class function TKnownClasses.IsBase(const AName: string): Boolean;
begin
  Result := MatchText(AName, KNOWN_BASES);
end;

class function TKnownClasses.MemberKeeps(const AName, AMember: string): Boolean;
begin
  Result := not SameText(AMember, 'Free') and not SameText(AMember, 'Destroy') and (not IsComponent(AName) or MatchText(AMember, KEEPING_MEMBERS));
end;

{ ----- TObjectCare ----- }

constructor TObjectCare.Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64);
begin
  inherited Create;
  FStore    := AStore;
  FLibStore := ALibStore;
  FFileId   := AFileId;
  FChains   := TDictionary<string, TArray<TChain>>.Create;
  FTexts    := TDictionary<string, string>.Create;
  FMembers  := TDictionary<string, Boolean>.Create;
  FVisited  := TDictionary<string, Boolean>.Create;
  FSelfEnds := TDictionary<string, Boolean>.Create;
  FProps    := TDictionary<string, string>.Create;
  FEndsSelf := TRegEx.Create(ENDS_SELF, OPTS);
  FHarmless := TRegEx.Create(HARMLESS_SELF, OPTS);
  FSelfWord := TRegEx.Create('\bSelf\b', OPTS);
  FOwnWord  := TRegEx.Create('(?<![.\w])([A-Za-z_]\w*)\b(\s*:=)?', OPTS);
  FBySelf   := TRegEx.Create('(?<![.\w])Self\s*\.\s*(?=\w)', OPTS);
  FOwnCall  := TRegEx.Create('(?<![.\w])(inherited\s+)?([A-Za-z_]\w*)\s*(?=[(;])', OPTS);
  FHeadName := TRegEx.Create('\.(\w+)(?:<[^>]*>)?\s*(?:[(:;]|$)', OPTS);
  FFirstParam := TRegEx.Create('^[^(;]*\(\s*(?:const\s+)?(\w+)', OPTS);
  FNotCalled := TRegEx.Create('\b(?:message|virtual|dynamic|override)\b', OPTS);
  FBySender := TRegEx.Create('^\(\s*(?:const\s+)?\w+\s*:\s*TObject\b', OPTS);
end;

constructor TObjectCare.CreateForSource(const ASource: string);
begin
  Create(nil, nil, 0);
  var Code: string := CodeOnly(ASource);
  var FileAndBlanks: TRegEx := TRegEx.Create('\s+in\b.*$|\s+', [roIgnoreCase, roSingleLine]);
  for var Clause: TMatch in TRegEx.Matches(Code, '\buses\b([^;]*);', OPTS) do
    for var Used: string in GroupText(Clause, 1).Split([',']) do
      FUses := FUses + [FileAndBlanks.Replace(Used, '')];
  for var Decl: TMatch in TRegEx.Matches(Code, '(?<![.\w])(\w+)\s*(?:<[^<>=]*>)?\s*=', OPTS) do FOwnNames := FOwnNames + [Decl.Groups[1].Value];
  FHelpers := TRegEx.IsMatch(Code, '\bhelper\s+(?:\([^)]*\)\s*)?for\b', OPTS);
end;

destructor TObjectCare.Destroy;
begin
  FProps.Free;
  FSelfEnds.Free;
  FVisited.Free;
  FMembers.Free;
  FTexts.Free;
  FChains.Free;
  inherited;
end;

{ The class and its ancestors, nearest first. An ancestor the project index does not know is looked up in the library. }
function TObjectCare.ChainFrom(const AStore: ISymbolStore; const ASym: TSymbol): TChain;

  procedure Put(const AFrom: ISymbolStore; const AWhat: TSymbol);
  begin
    var Ref: TClassRef;
    Ref.Store := AFrom;
    Ref.Sym   := AWhat;
    Result.Links := Result.Links + [Ref];
  end;

  procedure Climb(const AFrom: ISymbolStore; const AWhat: TSymbol);
  begin
    Put(AFrom, AWhat);
    for var Up: TTypeAncestor in AFrom.GetTransitiveAncestors(AWhat.Id) do
    begin
      if Up.Resolved then
      begin
        var Sym: TSymbol := AFrom.GetSymbolById(Up.SymbolId);
        if Sym.Kind = skClass then Put(AFrom, Sym);
        Continue;
      end;
      var Bare: string := Up.Name.Substring(Up.Name.LastIndexOf('.') + 1);
      { an interface by its name: I and a capital }
      if SameText(Up.Name, 'TObject') or (Length(Bare) > 1) and Bare.StartsWith('I') and CharInSet(Bare[2], ['A'..'Z']) then Continue;
      var Hits: Integer := 0;
      if Assigned(FLibStore) and (AFrom <> FLibStore) then
        for var Sym: TSymbol in FLibStore.FindSymbolsByExactName(Bare) do
          if (Sym.Kind = skClass) and not Sym.IsHelper and not IsHiddenFrom(Sym, IN_LIBRARY) and IsReadable(Sym)
            and UnitIsSeen(AFrom, AWhat.FileId, FLibStore.GetFilePath(Sym.FileId)) then
          begin
            Inc(Hits);
            if Hits = 1 then Climb(FLibStore, Sym);
          end;
      if (Hits = 0) and (Result.Known = '') then
      begin
        Result.Known := TKnownClasses.Find(AFrom, AWhat.FileId, Copy(Bare, 1, Pos('<', Bare + '<') - 1), if Bare.Contains('<') then -1 else 0);
        if Result.Known <> '' then Continue;
      end;
      if Hits <> 1 then Result.Complete := False;
    end;
  end;

begin
  Result.Links    := nil;
  Result.Complete := True;
  Result.Known    := '';
  Climb(AStore, ASym);
end;

{ The candidates for a type name: the one class the project resolves it to, else every class of that name in the library
  that this file can name (TBitmap is one of the VCL and one of FMX); an answer has to hold for all of them. A class of a
  unit this file does not use, or with another number of type parameters, is not the one that is meant: TMock<T> of one
  library is a record, TMock of another a class. Nor is one in the implementation section of another unit. }
function TObjectCare.ChainsOf(const ATypeName: string): TArray<TChain>;
var
  Arity: Integer;

  function IsMeant(const AStore: ISymbolStore; const ASym: TSymbol): Boolean;
  begin
    Result := (GenericArity(ASym.GenericParams) = Arity) and not IsHiddenFrom(ASym, if AStore = FStore then FFileId else IN_LIBRARY)
      and UnitIsSeen(FStore, FFileId, AStore.GetFilePath(ASym.FileId));
  end;

begin
  var Key: string := LowerCase(ATypeName);
  if FChains.TryGetValue(Key, Result) then Exit;
  Result := nil;
  var Bare: string := TRegEx.Replace(ATypeName, '<.*$', '').Trim;
  Bare := Bare.Substring(Bare.LastIndexOf('.') + 1);
  var Open: Integer := ATypeName.IndexOf('<');
  Arity := if Open < 0 then 0 else GenericArity(ATypeName.Substring(Open + 1, ATypeName.LastIndexOf('>') - Open - 1));
  if FStore = nil then
  begin
    var Found: TChain := Default(TChain);
    Found.Complete := True;
    Found.Known    := if MatchText(Bare, FOwnNames) then '' else TKnownClasses.Find(FUses, Bare, Arity);
    if Found.Known <> '' then Result := [Found];
    FChains.Add(Key, Result);
    Exit;
  end;
  var Own: TSymbol := ClassInReach(FStore, Bare, FFileId);
  if (Own.Id > 0) and not IsMeant(FStore, Own) then Own.Id := 0;
  if (Own.Id > 0) and (Own.Kind = skClass) then Result := [ChainFrom(FStore, Own)]
  else if (Own.Id <= 0) and Assigned(FLibStore) and ((Arity = 0) or (TKnownClasses.Find(FStore, FFileId, Bare, Arity) = '')) then
    { 2.13: a generic container of the RTL is taken from the table below: its source hands Self to the enumerators and helpers
      it makes, and the reading of the library then left TList<T> undecided although TStringList was proved }
    for var Sym: TSymbol in FLibStore.FindSymbolsByExactName(Bare) do
      if (Sym.Kind in [skClass, skRecord, skInterface]) and not Sym.IsHelper and IsReadable(Sym) and IsMeant(FLibStore, Sym) then
      begin
        if Sym.Kind <> skClass then Exit(nil); { it may be the one that is meant }
        Result := Result + [ChainFrom(FLibStore, Sym)];
      end;
  if (Result = nil) and (Own.Id <= 0) then
  begin
    var Chain: TChain := Default(TChain);
    Chain.Complete := True;
    Chain.Known    := TKnownClasses.Find(FStore, FFileId, Bare, Arity);
    if Chain.Known <> '' then Result := [Chain];
  end;
  FChains.Add(Key, Result);
end;

function TObjectCare.KnownWithoutIndex(const ATypeName: string): string;
begin
  Result := '';
  if FStore = nil then
    for var Chain: TChain in ChainsOf(ATypeName) do Result := Chain.Known;
end;

{ True when the source a library index was made from is on this disk. }
function TObjectCare.IsReadable(const ASym: TSymbol): Boolean;
begin
  Result := FileExists(FLibStore.GetFilePath(ASym.FileId));
end;

function TObjectCare.TextOf(const AClass: TClassRef): string;
begin
  var Path: string := AClass.Store.GetFilePath(AClass.Sym.FileId);
  if FTexts.TryGetValue(Path, Result) then Exit;
  Result := '';
  if (Path <> '') and FileExists(Path) then Result := CodeOnly(TSourcePage.ByteText(TSourceFile.ReadAllBytes(Path)));
  FTexts.Add(Path, Result);
end;

{ The bodies of all overloads of a method, code only. AMethod is a name or \w+ for every method. }
function TObjectCare.BodiesOf(const AClass: TClassRef; const AMethod: string): TArray<string>;
begin
  Result := nil;
  for var M: TMatch in TRegEx.Matches(TextOf(AClass), Format(
    '^[ \t]*(?:class[ \t]+)?(?:procedure|function|constructor)\s+(?:\w+(?:<[^>]*>)?\.)*%s(?:<[^>]*>)?\.%s\b[\s\S]*?^end[ \t]*;',
    [TRegEx.Escape(AClass.Sym.Name), AMethod]), OPTS) do
    Result := Result + [M.Value];
end;

class function TObjectCare.MemberAt(const AChain: TChain; const AName: string; AFrom: Integer; out AIndex: Integer): TSymbol;
begin
  for var K: Integer := AFrom to High(AChain.Links) do
  begin
    Result := AChain.Links[K].Store.FindChildSymbolByName(AChain.Links[K].Sym.Id, AName);
    AIndex := K;
    if Result.Id > 0 then Exit;
  end;
  Result := Default(TSymbol);
  AIndex := -1;
end;

{ The routine or field behind `read` or `write` (AWord) of a property, from its declaration or the one it repeats; '' when
  none is written. }
function TObjectCare.Accessor(const AChain: TChain; const AName: string; AFrom: Integer; const AWord: string): string;
begin
  Result := '';
  var At: Integer := AFrom;
  var Behind: TRegEx := TRegEx.Create('\b' + AWord + '\s+(\w+)', OPTS);
  repeat
    var Prop: TSymbol := MemberAt(AChain, AName, At, At);
    if (Prop.Id <= 0) or (Prop.Kind <> skProperty) then Exit;
    for var M: TMatch in TRegEx.Matches(TextOf(AChain.Links[At]), Format('\bproperty\s+%s\b[^;]*;', [TRegEx.Escape(AName)]), OPTS) do
    begin
      var Hit: TMatch := Behind.Match(M.Value);
      { several classes of one unit may have a property of this name: the one whose accessor this class has }
      var Ignored: Integer;
      if Hit.Success and (MemberAt(AChain, Hit.Groups[1].Value, At, Ignored).Id > 0) then Exit(Hit.Groups[1].Value);
    end;
    Inc(At);
  until At > High(AChain.Links);
end;

{ ABody without the places where the object keeps a reference to itself: `FList := Self`, `FItems := TItems.Create(Self)`, or
  `FPart.FOwner := Self` with a part this body makes. The same part given to somebody else takes the object along. A class variable is no such place, everybody reads it. }
function TObjectCare.WithoutInnerUse(const AChain: TChain; const ABody: string): string;

  function IsOwnField(const AName: string): Boolean;
  begin
    var At: Integer;
    Result := (MemberAt(AChain, AName, 0, At).Kind = skField) and (At >= 0)
      and not TRegEx.IsMatch(TextOf(AChain.Links[At]),
        '\bclass\s+(?:thread)?var\b(?:(?!\b(?:procedure|function|constructor|destructor|property|end|private|public|protected|published|strict)\b)[\s\S])*?\b' + TRegEx.Escape(AName) + '\s*[,:]', OPTS);
  end;

begin
  Result := ABody;
  for var M: TMatch in TRegEx.Matches(ABody, '(?<![.\w])(\w+)(\s*\.\s*\w+)?\s*:=\s*Self\s*(?=;|\bend\b|\belse\b)', OPTS) do
    if IsOwnField(M.Groups[1].Value)
       and ((GroupText(M, 2) = '') or TRegEx.IsMatch(ABody, '(?<![.\w])' + M.Groups[1].Value + '\s*:=\s*[\w.]+(?:<[^;]*?>)?\.Create\b', OPTS)) then
      Result := Result.Replace(M.Value, ' ');
  for var M: TMatch in TRegEx.Matches(ABody, '(?<![.\w])(\w+)\s*:=\s*[\w.]+(?:<[^;]*?>)?\.Create\w*\s*\(\s*Self\s*\)\s*(?=;|\bend\b|\belse\b)', OPTS) do
    if IsOwnField(M.Groups[1].Value) then Result := Result.Replace(M.Value, ' ');
  if FNilOwner then Result := TRegEx.Replace(Result, '\bif\s+(\w+)\s*<>\s*nil\s+then\s+\1\s*\.\s*InsertComponent\s*\(\s*Self\s*\)', ' ', OPTS);
end;

{ True when this method body frees the object or gives somebody a reference to it. }
function TObjectCare.LetsGoOfSelf(const AChain: TChain; const ABody: string): Boolean;
begin
  Result := FEndsSelf.IsMatch(ABody) or FSelfWord.IsMatch(FHarmless.Replace(WithoutInnerUse(AChain, ABody), ' '));
end;

{ The setter (AWrites) or getter of the property AName and the link that declares it (ALink); '' for any other word and for a
  property that is a field behind its name. }
function TObjectCare.RoutineBehind(const AChain: TChain; const AName: string; AWrites: Boolean; out ALink: Integer): string;
begin
  Result := '';
  ALink := -1;
  var Key: string := Format('%s#%s#%d', [ClassKey(AChain.Links[0].Sym, AChain.Links[0].Store), LowerCase(AName), Ord(AWrites)]);
  if not FProps.TryGetValue(Key, Result) then
  begin
    if MemberAt(AChain, AName, 0, ALink).Kind = skProperty then
    begin
      Result := Accessor(AChain, AName, ALink, if AWrites then 'write' else 'read');
      if (Result <> '') and (MemberAt(AChain, Result, 0, ALink).Kind not in ROUTINES) then Result := '';
    end;
    FProps.Add(Key, Result);
  end;
  if Result <> '' then MemberAt(AChain, Result, 0, ALink);
end;

{ True when no body of AMethod, looked for from link AFrom on, lets go of Self or ends the object. Everything it
  runs in the same object is followed, inherited bodies, own methods and what stands behind own properties: one that lets go
  decides at once, so a method seen before in the same question (ADepth > 0) needs no second look. }
function TObjectCare.BodyKeeps(const AChain: TChain; const AMethod: string; AFrom, ADepth: Integer): Boolean;
var
  Bodies: TArray<string>;
  At    : Integer;
begin
  var Key: string := Format('%s#%s#%d#%d', [ClassKey(AChain.Links[0].Sym, AChain.Links[0].Store), LowerCase(AMethod), AFrom, Ord(FNilOwner)]);
  if FMembers.TryGetValue(Key, Result) then Exit;
  if FVisited.ContainsKey(Key) then Exit(True);
  FVisited.Add(Key, True);
  Bodies := nil;
  At := AFrom - 1;
  while (Bodies = nil) and (At < High(AChain.Links)) do
  begin
    Inc(At);
    Bodies := BodiesOf(AChain.Links[At], AMethod);
  end;
  Result := Bodies <> nil;
  for var Written: string in Bodies do
  begin
    Result := Result and not LetsGoOfSelf(AChain, Written);
    if not Result then Break;
    var Body: string := FBySelf.Replace(Written, '');
    { Parent := AParent runs the setter, Total in an expression the getter }
    for var Used: TMatch in FOwnWord.Matches(Body) do
    begin
      var Behind: Integer;
      var Routine: string := RoutineBehind(AChain, Used.Groups[1].Value, GroupText(Used, 2) <> '', Behind);
      if (Routine = '') or SameText(Routine, AMethod) then Continue;
      var WasNil: Boolean := FNilOwner;
      FNilOwner := False; { what the setter gets is not looked at }
      try
        Result := BodyKeeps(AChain, Routine, Behind, ADepth + 1);
      finally
        FNilOwner := WasNil;
      end;
      if not Result then Break;
    end;
    if not Result then Break;
    var Seen: TArray<string> := [AMethod];
    for var Call: TMatch in FOwnCall.Matches(Body) do
    begin
      var Name: string := Call.Groups[2].Value;
      if SameText(Name, 'inherited') then Name := AMethod;
      var Above: Boolean := SameText(Call.Groups[2].Value, 'inherited') or (Call.Groups[1].Length > 0);
      if not Above and MatchText(Name, Seen) then Continue;
      if not Above then Seen := Seen + [Name];
      var Link: Integer;
      var Member: TSymbol := MemberAt(AChain, Name, if Above then At + 1 else 0, Link);
      if (Member.Id <= 0) or (Member.Kind not in ROUTINES) then Continue;
      if BodiesOf(AChain.Links[Link], Name) = nil then Continue;
      var OldNil: Boolean := FNilOwner;
      { nil only goes up with the first parameter }
      if Above and FNilOwner and not SameText(Call.Groups[2].Value, 'inherited') then
        FNilOwner := SameText(GroupText(TRegEx.Match(Body, '\binherited\s+' + Name + '\s*\(\s*(\w+)', OPTS), 1),
          GroupText(FFirstParam.Match(Body), 1));
      try
        Result := BodyKeeps(AChain, Name, Link, ADepth + 1);
      finally
        FNilOwner := OldNil;
      end;
      if not Result then Break;
    end;
  end;
  if ADepth > 0 then Exit;
  if Result then
    for var Seen: string in FVisited.Keys do FMembers.AddOrSetValue(Seen, True)
  else
    FMembers.AddOrSetValue(Key, False);
  FVisited.Clear;
end;

{ A class helper that this file sees declares a member of this name: which one a call means is not decided here. }
function TObjectCare.HelperHas(const AMember: string): Boolean;
begin
  if FStore = nil then Exit(FHelpers);
  Result := False;
  for var Sym: TSymbol in FStore.FindSymbolsByNameAnyCase(AMember) do
    if (Sym.ParentId > 0) and (Sym.Kind in [skMethod, skProperty]) then
    begin
      var Helper: TSymbol := FStore.GetSymbolById(Sym.ParentId);
      if Helper.IsHelper and (InReach(FStore, FFileId, [Helper]) <> nil) then Exit(True);
    end;
end;

{ True when a method that runs without being called by the owner ends the object: `Free;` in a message handler, in an
  overridden method, in an event handler (Action := caFree), FreeOnTerminate. A plain method is judged where it is called.
  The reference counting of an interfaced object runs only for somebody who got an interface, which is a hand-over seen
  elsewhere. }
function TObjectCare.EndsItself(const AClass: TClassRef): Boolean;
begin
  var Key: string := ClassKey(AClass.Sym, AClass.Store);
  if FSelfEnds.TryGetValue(Key, Result) then Exit;
  Result := False;
  for var Body: string in BodiesOf(AClass, '(?!_Release\b)\w+') do
    if FEndsSelf.IsMatch(Body) then
    begin
      var Name: string := GroupText(FHeadName.Match(Body), 1);
      var Method: TSymbol := AClass.Store.FindChildSymbolByName(AClass.Sym.Id, Name);
      Result := (Method.Id <= 0) or FNotCalled.IsMatch(Method.Directives) or FBySender.IsMatch(Method.Signature);
      if Result then Break;
    end;
  FSelfEnds.Add(Key, Result);
end;

function TObjectCare.MakerMustFree(const ATypeName, ACtor: string; ANilOwner: Boolean): Boolean;
begin
  var Chains: TArray<TChain> := ChainsOf(ATypeName);
  Result := Chains <> nil;
  for var Chain: TChain in Chains do
  begin
    if not Chain.Complete then Exit(False);
    for var Link: TClassRef in Chain.Links do
      if TextOf(Link) = '' then Exit(False);
    var At: Integer;
    var Ctor: TSymbol := MemberAt(Chain, ACtor, 0, At);
    { a known component: only the constructor it inherits, called with nil, leaves it without an owner }
    if TKnownClasses.IsComponent(Chain.Known) and ((Ctor.Id > 0) or not ANilOwner) then Exit(False);
    { no constructor of its own: the one of TObject }
    FNilOwner := ANilOwner;
    var Kept: Boolean := (Ctor.Id <= 0) or (BodiesOf(Chain.Links[At], ACtor) = nil) or BodyKeeps(Chain, ACtor, At, 0);
    FNilOwner := False;
    if Kept and (MemberAt(Chain, 'AfterConstruction', 0, At).Id > 0) and (BodiesOf(Chain.Links[At], 'AfterConstruction') <> nil) then
      Kept := BodyKeeps(Chain, 'AfterConstruction', At, 0);
    if not Kept then Exit(False);
    for var Link: TClassRef in Chain.Links do
      if not SameText(Link.Sym.Name, 'TObject') and EndsItself(Link) then Exit(False);
  end;
end;

function TObjectCare.KeepsIn(const AChain: TChain; const AMember: string; AUse: TMemberUse): Boolean;  // dl:ok too-many-exit-points@8e22 -- REVIEWED 2026-12-25 FLOWPREC29: one guard per kind of node or symbol; each answers the question, a single exit would only nest them
begin
  var At: Integer;
  var Member: TSymbol := MemberAt(AChain, AMember, 0, At);
  if Member.Id <= 0 then Exit((AChain.Known <> '') and TKnownClasses.MemberKeeps(AChain.Known, AMember));
  if Member.Kind = skField then Exit(True);
  if Member.Kind = skProperty then
  begin
    var Acc: string := Accessor(AChain, AMember, At, if AUse = muWrite then 'write' else 'read');
    if Acc = '' then Exit(False);
    var AccAt: Integer;
    var Behind: TSymbol := MemberAt(AChain, Acc, 0, AccAt);
    Exit((Behind.Id > 0) and ((Behind.Kind = skField) or BodyKeeps(AChain, Acc, AccAt, 0)));
  end;
  if Member.Kind not in ROUTINES then Exit(False);
  { a method read as a value: a parameterless function is called, anything else is a method pointer that keeps the object }
  if (AUse = muWrite) or (AUse = muRead) and not Member.Signature.Trim.StartsWith(':') then Exit(False);
  Result := BodyKeeps(AChain, AMember, At, 0);
end;

function TObjectCare.MemberKeeps(const ATypeName, AMember: string; AUse: TMemberUse): Boolean;
begin
  if MatchText(AMember, ['ClassName', 'ClassType', 'ClassNameIs', 'InheritsFrom', 'InstanceSize', 'ToString', 'GetHashCode', 'UnitName']) then Exit(True);
  var Chains: TArray<TChain> := ChainsOf(ATypeName);
  if (Chains = nil) or HelperHas(AMember) then Exit(False);
  for var Chain: TChain in Chains do
    if not KeepsIn(Chain, AMember, AUse) then Exit(False);
  Result := True;
end;

{ ----- LeakProof ----- }

type
  { what an item does to the object }
  TItemEffect = (ieNone, ieCreates, ieHandles, ieReplaces);

function LeakProof(ACfg: TCfg; AVars: TRoutineVarTable; AIdx: Integer; const ASrc: TBytes; ACare: TObjectCare;  // dl:ok routine-nesting-depth@aef1 -- REVIEWED 2026-12-25: FLOWPREC29: the nested routines share the graph, the slot and what was seen so far; outside they would each take the same six parameters
  const AOwns: TCallArgOwns; out ALine: Integer): TLeakProof;
var
  Types   : TArray<string>;              { the classes made for the variable }
  Known   : Boolean;                     { every creation leaves the object to us }
  Seen    : TDictionary<Cardinal, Boolean>; { start of every mention inside the graph }
  Effects : TArray<TArray<TItemEffect>>;
  Reached : TArray<Boolean>;

  function IsVar(const N: TTSNode): Boolean;
  begin
    Result := (N.NodeType = 'identifier') and (AVars.IndexOfAt(NodeText(N, ASrc), Integer(N.StartByte)) = AIdx);
  end;

  { True when a mention below N lets go of the object. AWritten is the member path being assigned to, null elsewhere. }
  function LetsGo(const N, AWritten: TTSNode): Boolean;  // dl:ok too-many-exit-points@c6b3 -- REVIEWED 2026-12-25 FLOWPREC29: one guard per kind of node or symbol; each answers the question, a single exit would only nest them
  begin
    if N.IsNull then Exit(False);
    var K: string := N.NodeType;
    if K = 'identifier' then
    begin
      Result := IsVar(N);
      if Result then Seen.AddOrSetValue(N.StartByte, True);
      Exit;
    end;
    if K = 'exprDot' then
    begin
      var Left: TTSNode := N.ChildByField('lhs');
      if not IsVar(Left) then Exit(LetsGo(Left, AWritten));
      Seen.AddOrSetValue(Left.StartByte, True);
      var Up: TTSNode := N.Parent;
      var Use: TMemberUse := muRead;
      if not AWritten.IsNull and (AWritten.StartByte = N.StartByte) and (AWritten.EndByte = N.EndByte) then Use := muWrite
      else if (Up.NodeType = 'statement') or (Up.NodeType = 'exprCall') and (Up.ChildByField('entity').StartByte = N.StartByte) then Use := muCall
      else if (Up.NodeType = 'exprUnary') and (Up.ChildByField('operator').NodeType = 'kAt') then Exit(True);
      for var One: string in Types do
        if not ACare.MemberKeeps(One, NodeStr(N.ChildByField('rhs'), ASrc).Trim, Use) then Exit(True);
      Exit(False);
    end;
    if (K = 'exprSubscript') and IsVar(N.ChildByField('entity')) then
    begin
      { the default property: List[I] }
      Seen.AddOrSetValue(N.ChildByField('entity').StartByte, True);
      Result := False;
      for var I: Integer := 1 to N.NamedChildCount - 1 do
        if LetsGo(N.NamedChild(I), Default(TTSNode)) then Result := True;
      Exit;
    end;
    if K = 'exprCall' then
    begin
      var Callee: TTSNode := N.ChildByField('entity');
      Result := LetsGo(Callee, Default(TTSNode));
      var Args: TTSNode := N.ChildByField('args');
      if Args.IsNull then Exit;
      for var I: Integer := 0 to Args.NamedChildCount - 1 do
        if IsVar(Args.NamedChild(I)) then
        begin
          Seen.AddOrSetValue(Args.NamedChild(I).StartByte, True);
          if (Callee.NodeType <> 'identifier') or not Assigned(AOwns) or AOwns(NodeStr(Callee, ASrc).Trim, I) then Result := True;
        end
        else if LetsGo(ArgValueNode(Args.NamedChild(I)), Default(TTSNode)) then Result := True;
      Exit;
    end;
    Result := False;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
      if LetsGo(N.NamedChild(I), AWritten) then Result := True;
  end;

  { `T.Create(..)` or `T.Create`: the type, the constructor, and whether its first argument is nil. }
  procedure Constructed(const ARhs: TTSNode; out AType, ACtor: string; out ANilOwner: Boolean);
  begin
    var Dot: TTSNode := ARhs;
    ANilOwner := False;
    if Dot.NodeType = 'exprCall' then
    begin
      var Args: TTSNode := Dot.ChildByField('args');
      ANilOwner := not Args.IsNull and (Args.NamedChildCount > 0) and SameText(NodeStr(Args.NamedChild(0), ASrc).Trim, 'nil');
      Dot := Dot.ChildByField('entity');
    end;
    AType := NodeStr(Dot.ChildByField('lhs'), ASrc).Trim;
    ACtor := NodeStr(Dot.ChildByField('rhs'), ASrc).Trim;
  end;

  function EffectOf(const AItem: TCfgItem): TItemEffect;
  begin
    if AItem.Opaque or AItem.WithEntity then
    begin
      { a with body: whose member a name is cannot be told here }
      Exit(if LetsGo(AItem.Node, Default(TTSNode)) or TRegEx.IsMatch(NodeStr(AItem.Node, ASrc), '\b' + AVars.Get(AIdx).Name + '\b', [roIgnoreCase])
        then ieHandles else ieNone);
    end;
    if AItem.Node.NodeType = 'identifier' then
    begin
      { the list of a for..in }
      if IsVar(AItem.Node) then Seen.AddOrSetValue(AItem.Node.StartByte, True);
      Exit(ieNone);
    end;
    if AItem.Node.NodeType <> 'assignment' then Exit(if LetsGo(AItem.Node, Default(TTSNode)) then ieHandles else ieNone);
    var Lhs: TTSNode := AItem.Node.ChildByField('lhs');
    var Rhs: TTSNode := AItem.Node.ChildByField('rhs');
    var Gone: Boolean := LetsGo(Rhs, Default(TTSNode));
    if AssignmentTargetIndex(AItem.Node, ASrc, AVars) <> AIdx then
    begin
      if LetsGo(Lhs, Lhs) then Gone := True;
      Exit(if Gone then ieHandles else ieNone);
    end;
    if IsVar(Lhs) then Seen.AddOrSetValue(Lhs.StartByte, True);
    if Gone then Exit(ieHandles);
    Result := if ExprIsConstructor(Rhs, ASrc) then ieCreates else ieReplaces;
  end;

  { The class of every creation. }
  procedure ReadCreations;
  begin
    Known := True;
    Types := nil;
    for var Block: TCfgBlock in ACfg.Blocks do
      for var Item: TCfgItem in Block.Items do
        if not Item.Opaque and (Item.Node.NodeType = 'assignment') and (AssignmentTargetIndex(Item.Node, ASrc, AVars) = AIdx)
           and ExprIsConstructor(Item.Node.ChildByField('rhs'), ASrc) then
        begin
          var Made, Ctor: string;
          var NilOwner: Boolean;
          Constructed(Item.Node.ChildByField('rhs'), Made, Ctor, NilOwner);
          if not ACare.MakerMustFree(Made, Ctor, NilOwner) then Known := False;
          if not MatchText(Made, Types) then Types := Types + [Made];
        end;
    if Types = nil then Known := False;
  end;

  { True when the routine mentions the variable where the graph has no item. }
  function MentionedElsewhere(const N: TTSNode): Boolean;
  begin
    var K: string := N.NodeType;
    if K = 'identifier' then Exit(IsVar(N) and not Seen.ContainsKey(N.StartByte));
    if StartsText('decl', K) or (K = 'varAssignDef') then Exit(False);
    Result := False;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
    begin
      var Sub: TTSNode := N.NamedChild(I);
      if (K = 'exprDot') and (Sub.StartByte = N.ChildByField('rhs').StartByte) then Continue;
      if (K = 'exprArgNamed') and (Sub.StartByte <> N.ChildByField('value').StartByte) then Continue;
      if (Sub.NodeType = 'defProc') or (Sub.NodeType = 'lambda') or (Sub.NodeType = 'asm') or Sub.IsError then
      begin
        if TRegEx.IsMatch(NodeStr(Sub, ASrc), '\b' + AVars.Get(AIdx).Name + '\b', [roIgnoreCase]) then Exit(True);
      end
      else if MentionedElsewhere(Sub) then Exit(True);
    end;
  end;

  { No item that can run after item AFirst - 1 of ABlock handles the object before the variable gets another one. }
  function NothingHandles(ABlock, AFirst: Integer; ADone: TDictionary<Integer, Boolean>): Boolean;
  begin
    for var I: Integer := AFirst to High(Effects[ABlock]) do
      case Effects[ABlock][I] of
        ieHandles: Exit(False);
        ieCreates, ieReplaces: Exit(True);
      end;
    for var S: Integer in ACfg.Blocks[ABlock].Succ do
      if not ADone.ContainsKey(S) then
      begin
        ADone.Add(S, True);
        if not NothingHandles(S, 0, ADone) then Exit(False);
      end;
    Result := True;
  end;

  function NeverHandledFrom(out ACreateLine: Integer): Boolean;
  begin
    Result := False;
    for var B: Integer := 0 to ACfg.BlockCount - 1 do
      for var I: Integer := 0 to High(Effects[B]) do
        if Reached[B] and (Effects[B][I] = ieCreates) then
        begin
          var Done: TDictionary<Integer, Boolean> := TDictionary<Integer, Boolean>.Create;
          try
            if NothingHandles(B, I + 1, Done) then
            begin
              ACreateLine := Integer(ACfg.Blocks[B].Items[I].Node.StartPoint.Row) + 1;
              Exit(True);
            end;
          finally
            Done.Free;
          end;
        end;
  end;

  function OpenAfter(ABlock: Integer; AOpen: Boolean): Boolean;
  begin
    Result := AOpen;
    for var E: TItemEffect in Effects[ABlock] do
      case E of
        ieCreates            : Result := True;
        ieHandles, ieReplaces: Result := False;
      end;
  end;

  { The graph leads a raise to the exit. Inside the body of a try..except it goes to the handler, which has its own way. }
  function RaisesIntoHandler(ABlock: Integer): Boolean;
  begin
    Result := False;
    if ACfg.Blocks[ABlock].Items.Count = 0 then Exit;
    var N: TTSNode := ACfg.Blocks[ABlock].Items.Last.Node;
    if not ACfg.Blocks[ABlock].NoReturn and not TRegEx.IsMatch(NodeStr(N, ASrc), '^\s*(?:raise|Abort)\b', [roIgnoreCase]) then Exit;
    var Start: Cardinal := N.StartByte;
    while not N.IsNull and (N.StartByte <> ACfg.RoutineNode.StartByte) do
    begin
      if N.NodeType = 'try' then
        for var I: Integer := 0 to N.NamedChildCount - 1 do
          if (N.NamedChild(I).NodeType = 'kExcept') and (N.NamedChild(I).StartByte > Start) then Exit(True);
      N := N.Parent;
    end;
  end;

  { A block in front of the exit that every path enters or leaves with the object open. Open starts as "yes" everywhere
    and only ever falls, so what stays is true on all paths. }
  function OpenWayOut(out ALastLine: Integer): Boolean;
  var
    Open: TArray<Boolean>;
  begin
    SetLength(Open, ACfg.BlockCount);
    for var B: Integer := 0 to High(Open) do Open[B] := B <> ACfg.EntryIdx;
    var Fell: Boolean := True;
    while Fell do
    begin
      Fell := False;
      for var B: Integer := 0 to High(Open) do
        if Reached[B] and not OpenAfter(B, Open[B]) then
          for var S: Integer in ACfg.Blocks[B].Succ do
            if Open[S] then
            begin
              Open[S] := False;
              Fell := True;
            end;
    end;
    Result := False;
    ALastLine := 0;
    for var P: Integer in ACfg.Blocks[ACfg.ExitIdx].Pred do
      if Reached[P] and not ACfg.Blocks[P].EndsProcess and OpenAfter(P, Open[P]) and not RaisesIntoHandler(P) then
      begin
        var Last: Integer := ACfg.Blocks[P].Items.Count - 1;
        if Last >= 0 then ALastLine := Integer(ACfg.Blocks[P].Items[Last].Node.StartPoint.Row) + 1;
        Exit(True);
      end;
  end;

  procedure MarkReached(ABlock: Integer);
  begin
    if Reached[ABlock] then Exit;
    Reached[ABlock] := True;
    for var S: Integer in ACfg.Blocks[ABlock].Succ do MarkReached(S);
  end;

begin
  Result := lpNone;
  ALine  := 0;
  if ACfg.Skipped or AVars.Get(AIdx).Captured then Exit;
  ReadCreations;
  if not Known then Exit;
  Seen := TDictionary<Cardinal, Boolean>.Create;
  try
    SetLength(Effects, ACfg.BlockCount);
    SetLength(Reached, ACfg.BlockCount);
    MarkReached(ACfg.EntryIdx);
    for var B: Integer := 0 to ACfg.BlockCount - 1 do
    begin
      SetLength(Effects[B], ACfg.Blocks[B].Items.Count);
      for var I: Integer := 0 to High(Effects[B]) do Effects[B][I] := EffectOf(ACfg.Blocks[B].Items[I]);
    end;
    if MentionedElsewhere(ACfg.RoutineNode) then Exit;
    if NeverHandledFrom(ALine) then Exit(lpNever);
    if OpenWayOut(ALine) then Exit(lpWayOut);
  finally
    Seen.Free;
  end;
end;

end.
