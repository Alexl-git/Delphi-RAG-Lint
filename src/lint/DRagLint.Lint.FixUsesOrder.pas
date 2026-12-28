unit DRagLint.Lint.FixUsesOrder;

{ 2.8 FIXPROOF28. Moving a unit from the interface uses to the implementation uses changes when it is initialised: later than every
  unit the interface still uses. Units initialise in depth-first post-order over the uses clauses (the model of
  DRagLint.Lint.InitSections, checked against the Win64 compiler). The order of the initialization code does not change when nothing
  that runs such code is waiting for the moved unit: each unit it brings in that has code to run is brought in by an earlier unit of
  the same clause too. A clause with a condition or an include in it is not proved.
  The unit also changes its place in the search for a name: afterwards it hides what the units behind its old place declare. So no name it
  shares with one of them may stand in the host, and a helper never moves. }

interface

uses
  DRagLint.Core.Model
  ;

/// <summary>Why moving the used unit of a uses-movable-to-implementation finding may change the order of the initialization code.</summary>
/// <param name="AFinding">The finding.</param>
/// <returns>'' when it is proved that the order stays; else one reason, worded to follow a colon.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries. Not thread-safe.</remarks>
function WhyInitOrderMayChange(const AFinding: TLintFinding): string;

/// <summary>Names the findings whose fixes one run may write together: an entry another fix takes away proves nothing.</summary>
/// <param name="AFindings">Every finding of the run a fixer may get; nil ends the run.</param>
/// <remarks>Not thread-safe.</remarks>
procedure SetFixUsesOrderRun(const AFindings: TArray<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , System.IOUtils
  , DRagLint.Core.Encoding
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.FixProof
  ;

const
  RULE_UNUSED = 'unused-unit-in-uses';
  { what a short unit name stands for }
  SCOPES: array[0..6] of string = ('', 'system.', 'winapi.', 'vcl.', 'data.', 'system.win.', 'xml.');
  CODE_WORDS = '\b(initialization|finalization|external|class\s+(constructor|destructor|var|operator)|helper\s+for|asm)\b';

type
  TReach = class
  private
    FStore  : ISymbolStore          ;
    FProof  : TProof                ;
    FPlain  : TDictionary<string, string>;
    function UnitFile(const AName: string; out AFileId: Int64): Boolean;
    class function LibraryName(const AName: string): string; static;
    function RunsCode(const APath: string): Boolean;
  public
    Why     : string                ;
    Seen    : TDictionary<string, Boolean>;   { every unit reached }
    WithCode: TDictionary<string, Boolean>;   { those whose initialization or finalization runs code, and all of the library }
    constructor Create(const AStore: ISymbolStore; const AProof: TProof);
    destructor Destroy; override;
    function Walk(const AName: string): Boolean;
    function Clear: TReach;
  end;

var
  GRun: TArray<TLintFinding>;

procedure SetFixUsesOrderRun(const AFindings: TArray<TLintFinding>);
begin
  GRun:= AFindings;
end;

{ the source without comments and with blanked string literals; directives stay }
function WithoutComments(const AText: string): string;
begin
  Result:= TRegEx.Replace(AText, '''[^''\r\n]*''|//[^\r\n]*|\{(?!\$)[^}]*\}|\(\*(?!\$)[\s\S]*?\*\)', ' ');
end;

function PlainSource(const APath: string): string;
begin
  Result:= WithoutComments(TSourceFile.ReadAllText(APath));
end;

{ Does a uses clause hold a condition or an include, or stand in a conditional part? AText: without comments. }
function UsesClauseIsConditional(const AText: string): Boolean;
var
  Depth: Integer;
begin
  Depth:= 0;
  for var M: TMatch in TRegEx.Matches(AText, '\{\$(IF\w*|ENDIF|IFEND)\b[^}]*\}|\(\*\$|\{\$I(NCLUDE)?\s[^}]*\}|\buses\b[^;]*;', [roIgnoreCase]) do
  begin
    if M.Value.StartsWith('(*') then Exit(True);
    if M.Value.StartsWith('{$END', True) or M.Value.StartsWith('{$IFEND', True) then Dec(Depth)
    else if TRegEx.IsMatch(M.Value, '^\{\$I(NCLUDE)?\s', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@7630 -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
    begin
      { an include of code could hold a uses clause of its own; the switch I+ is no include }
      if not TRegEx.IsMatch(M.Value, '^\{\$I(NCLUDE)?\s*[+-]', [roIgnoreCase]) then Exit(True);  // dl:ok regex-created-in-loop@4d4c -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
    end
    else if M.Value.StartsWith('{$IF', True) then Inc(Depth)
    else if (Depth > 0) or TRegEx.IsMatch(M.Value, '\{\$(IF|I\s|INCLUDE|ELSE|ENDIF)', [roIgnoreCase]) then Exit(True);  // dl:ok regex-created-in-loop@2ba0 -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
  end;
  Result:= False;
end;

{ ---- TReach ---- }

constructor TReach.Create(const AStore: ISymbolStore; const AProof: TProof);
begin
  inherited Create;
  FStore:= AStore;
  FProof:= AProof;
  FPlain:= TDictionary<string, string>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  WithCode:= TDictionary<string, Boolean>.Create;
end;

destructor TReach.Destroy;
begin
  WithCode.Free;
  Seen.Free;
  FPlain.Free;
  inherited;
end;

function TReach.Clear: TReach;
begin
  Seen.Clear;
  WithCode.Clear;
  Why:= '';
  Result:= Self;
end;

{ the one unit of the project with that name }
function TReach.UnitFile(const AName: string; out AFileId: Int64): Boolean;
var
  Hits: TArray<TSymbol>;
begin
  Hits:= FStore.FindSymbolsByNameOfKinds(AName, [skUnit]);
  Result:= Length(Hits) = 1;
  AFileId:= if Result then Hits[0].FileId else 0;
end;

{ the full name of the library unit AName stands for, '' when the library has none }
class function TReach.LibraryName(const AName: string): string;
begin
  for var Lib: ISymbolStore in FixProofLibraries do
    for var Scope: string in SCOPES do
      if Lib.FindSymbolsByNameOfKinds(Scope + AName, [skUnit]) <> nil then Exit(LowerCase(Scope + AName));
  Result:= '';
end;

{ Does the unit run code when the program starts or ends, or release a global whose release runs code? }
function TReach.RunsCode(const APath: string): Boolean;
var
  Text: string;
begin
  Text:= FPlain[APath];
  { in a branch this build leaves out may be a global whose type the index does not know }
  if TRegEx.IsMatch(Text, CODE_WORDS, [roIgnoreCase]) or TRegEx.IsMatch(Text, '\{\$IF', [roIgnoreCase]) then Exit(True);
  for var S: TSymbol in FStore.FindSymbolsByFile(APath) do
  begin
    if S.Kind in [skInitialization, skFinalization] then Exit(True);
    if (S.Kind = skVarDecl) and (FProof.UseOf(NormType(S.Signature)) <> tuPlain) then Exit(True);
  end;
  Result:= False;
end;

{ every unit AName brings in; False with Why when one of them is not known for certain }
function TReach.Walk(const AName: string): Boolean;  // dl:ok too-many-exit-points@3775 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Key, Path, Lib: string;
  FileId        : Int64 ;
begin
  Key:= LowerCase(AName);
  if Seen.ContainsKey(Key) then Exit(True);
  if not UnitFile(AName, FileId) then
  begin
    Lib:= LibraryName(AName);
    if Lib = '' then
    begin
      Why:= Format('the unit %s is in no index', [AName]);
      Exit(False);
    end;
    { what a library unit brings in is not followed: the unit itself has to be there earlier }
    Seen.AddOrSetValue(Lib, True);
    WithCode.AddOrSetValue(Lib, True);
    Exit(True);
  end;
  Seen.Add(Key, True);
  Path:= FStore.GetFilePath(FileId);
  if not FPlain.ContainsKey(Path) then
  begin
    if not TFile.Exists(Path) then
    begin
      Why:= Format('the source of the unit %s is not there', [AName]);
      Exit(False);
    end;
    FPlain.Add(Path, PlainSource(Path));
  end;
  if UsesClauseIsConditional(FPlain[Path]) then
  begin
    Why:= Format('the uses clause of %s depends on a condition or an include file', [AName]);
    Exit(False);
  end;
  if RunsCode(Path) then WithCode.Add(Key, True);
  for var U: TUnitUse in FStore.GetUnitUsesForFile(FileId) do
    if not Walk(U.UnitName) then Exit(False);
  Result:= True;
end;

{ another fix of this run may take the entry AUse of AFile away }
function MayGoToo(const AFile: string; const AUse: TUnitUse): Boolean;
begin
  for var F: TLintFinding in GRun do
    if SameText(F.FilePath, AFile) and (F.StartLine = AUse.StartLine) and (F.StartCol = AUse.StartCol) then Exit(True);
  Result:= False;
end;

{ the store that holds the unit AName and the path it has there; nil when none does }
function StoreOfUnit(const AStore: ISymbolStore; const AName: string; out APath: string): ISymbolStore;
var
  Hits: TArray<TSymbol>;
begin
  Hits:= AStore.FindSymbolsByNameOfKinds(AName, [skUnit]);
  if Length(Hits) > 1 then Exit(nil);
  if Hits <> nil then
  begin
    APath:= AStore.GetFilePath(Hits[0].FileId);
    Exit(AStore);
  end;
  for var Lib: ISymbolStore in FixProofLibraries do
    for var Scope: string in SCOPES do
    begin
      Hits:= Lib.FindSymbolsByNameOfKinds(Scope + AName, [skUnit]);
      if Hits = nil then Continue;
      APath:= Lib.GetFilePath(Hits[0].FileId);
      Exit(Lib);
    end;
  Result:= nil;
end;

{ Is S a name other units can write without a dot: declared in the unit itself, or a value of an enumeration? }
function IsBareName(const AStore: ISymbolStore; const S: TSymbol): Boolean;
begin
  Result:= (S.Kind = skEnumValue) or ((S.ParentId <> 0) and (S.Kind not in [skUnit, skInitialization, skFinalization])
    and (AStore.GetSymbolById(S.ParentId).Kind = skUnit));
end;

{ Would a name in the host mean something else once the unit AMoved stands in the implementation uses? APassed: the units whose names it
  hides from then on, the later ones of the interface and all of the implementation. }
function WhyNameMayChange(const AStore: ISymbolStore; const AHost, AMoved: string; const APassed: TArray<string>): string;  // dl:ok too-many-exit-points@dc01 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Path, Other, Head, Text: string;
  Names, Words           : TDictionary<string, Boolean>;
  Home                   : ISymbolStore;
begin
  if (StoreOfUnit(AStore, AMoved, Path) <> AStore) or not TFile.Exists(Path) then Exit(Format('%s is no unit of the project', [AMoved]));
  Text:= PlainSource(Path);
  if TRegEx.IsMatch(Text, 'helper\s+for\b|\{\$IF', [roIgnoreCase]) then
    Exit(Format('%s declares a helper or depends on a condition, so the names it brings are not known', [AMoved]));
  Text:= PlainSource(AHost);
  Head:= Copy(Text, 1, TRegEx.Match(Text, '\bimplementation\b', [roIgnoreCase]).Index);
  Words:= TDictionary<string, Boolean>.Create;
  Names:= TDictionary<string, Boolean>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, '\w+') do Words.AddOrSetValue(LowerCase(M.Value), True);
    for var S: TSymbol in AStore.FindSymbolsByFile(Path) do
      if IsBareName(AStore, S) and Words.ContainsKey(LowerCase(S.Name)) then Names.AddOrSetValue(LowerCase(S.Name), True);
    for var Name: string in Names.Keys do
      if TRegEx.IsMatch(Head, '\b' + TRegEx.Escape(Name) + '\b', [roIgnoreCase]) then
        Exit(Format('the interface names %s, which %s declares', [Name, AMoved]));
    for var Unt: string in APassed do
    begin
      Home:= StoreOfUnit(AStore, Unt, Other);
      if Home = nil then Exit(Format('the names of the unit %s are not known', [Unt]));
      { a branch this build leaves out may declare more than the index holds }
      if (Home = AStore) and not TFile.Exists(Other) then Exit(Format('the source of the unit %s is not there', [Unt]));
      Text:= if Home = AStore then PlainSource(Other) else '';
      var Open: Boolean:= TRegEx.IsMatch(Text, '\{\$IF', [roIgnoreCase]);  // dl:ok regex-created-in-loop@61be -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
      for var Name: string in Names.Keys do
      begin
        if Open and TRegEx.IsMatch(Text, '\b' + TRegEx.Escape(Name) + '\b', [roIgnoreCase]) then
          Exit(Format('%s may also stand for a name of %s', [Name, Unt]));
        for var S: TSymbol in Home.FindSymbolsByNameAnyCase(Name) do
          if IsBareName(Home, S) and SameText(Home.GetFilePath(S.FileId), Other) then
            Exit(Format('%s and %s both declare %s: the last one in the uses clauses wins', [AMoved, Unt, S.Name]));
      end;
    end;
  finally
    Names.Free;
    Words.Free;
  end;
  Result:= '';
end;

function WhyInitOrderMayChange(const AFinding: TLintFinding): string;  // dl:ok too-many-exit-points@0122 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  P      : TProof;
  Passed : TArray<string>;
  Reach  : TReach;
  Own    : string;
  Moved  : TUnitUse;
  Before : TArray<TUnitUse>;
  Open   : TArray<string>;
begin
  if not P.Open(AFinding.FilePath) or (P.Store = nil) or (P.FileId = 0) then Exit('there is no index of the unit');  // dl:ok maybe-used-before-assignment@1ac8 -- REVIEWED 2026-12-25 FIXPROOF28: P is filled by its own method P.Open
  for var F: TLintFinding in GRun do
    if SameText(F.RuleId, RULE_UNUSED) then
      Exit('this run may also take unused units away, which changes what the others bring in; fix ' + RULE_UNUSED + ' first');
  if UsesClauseIsConditional(PlainSource(AFinding.FilePath)) then
    Exit('the uses clause depends on a condition or an include file');
  Moved:= Default(TUnitUse);
  Before:= nil;
  Passed:= nil;
  for var U: TUnitUse in P.Store.GetUnitUsesForFile(P.FileId) do
    if (U.Section = uusInterface) and ((U.StartLine < AFinding.StartLine) or ((U.StartLine = AFinding.StartLine) and (U.StartCol < AFinding.StartCol))) then
      Before:= Before + [U]
    else if (U.Section = uusInterface) and (U.StartLine = AFinding.StartLine) and (U.StartCol = AFinding.StartCol) then Moved:= U
    else Passed:= Passed + [U.UnitName];
  if Moved.UnitName = '' then Exit('the index is older than the file');
  Result:= WhyNameMayChange(P.Store, AFinding.FilePath, Moved.UnitName, Passed);
  if Result <> '' then Exit;
  Own:= '';
  for var S: TSymbol in P.Store.FindSymbolsByFile(AFinding.FilePath) do
    if S.Kind = skUnit then Own:= LowerCase(S.Name);
  Reach:= TReach.Create(P.Store, P);
  try
    if not Reach.Walk(Moved.UnitName) then Exit(Reach.Why);
    if (Own = '') or Reach.Seen.ContainsKey(Own) then Exit(Format('%s uses this unit back', [Moved.UnitName]));
    Open:= Reach.WithCode.Keys.ToArray;
    for var B: TUnitUse in Before do
    begin
      if Length(Open) = 0 then Break;
      if MayGoToo(AFinding.FilePath, B) then Continue;
      if not Reach.Clear.Walk(B.UnitName) or Reach.Seen.ContainsKey(Own) then Continue;
      var Left: TArray<string>:= nil;
      for var One: string in Open do
        if not Reach.Seen.ContainsKey(One) then Left:= Left + [One];
      Open:= Left;
    end;
  finally
    Reach.Free;
  end;
  Result:= if Length(Open) = 0 then '' else
    Format('%s runs code at start-up or shutdown and no earlier unit of the clause brings it in: it would start later', [Open[0]]);
end;

end.
