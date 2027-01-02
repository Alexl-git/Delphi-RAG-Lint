unit DRagLint.Report.TextsCode.Classes;

{ drag-lint 2.20, translation helper, lane TRANS320: the classes, records and interfaces of the files export-texts reads, with the types of their
  members. `Settings.DbWord` is followed as the member of one class: a password in it is masked, and a caption of the same name in another class
  is not touched by it. No index is needed for this. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>A type as it stands in a file; the uses clauses of this file say which one it is.</summary>
  TTypeAt = record
    /// <summary>The number of the file.</summary>
    FileNo: Integer;
    /// <summary>The name from TypeText, lower case; [] behind it = a list of these. '' = not known.</summary>
    Text: string;
    /// <summary>A type in a file.</summary>
    /// <param name="pFile">The number of the file.</param>
    /// <param name="pText">The name from TypeText.</param>
    /// <returns>The record.</returns>
    class function Make(pFile: Integer; const pText: string): TTypeAt; static;
  end;

  /// <summary>A member of a class.</summary>
  TClassMember = record
    /// <summary>Its type, or what the function gives, from TypeText; '' = none or not known.</summary>
    TypeName: string;
    /// <summary>A method.</summary>
    IsMethod: Boolean;
    /// <summary>A method that takes the place of one of an ancestor.</summary>
    IsOverride: Boolean;
  end;

  /// <summary>How much is known about a class or a member.</summary>
  TClassState = (
    /// <summary>It can be one of several.</summary>
    csUnknown,
    /// <summary>It is declared in none of the files that are read.</summary>
    csLibrary,
    /// <summary>It is this one.</summary>
    csKnown);

  /// <summary>A class, a record, an interface, or a second name of a type. Names are lower case.</summary>
  TTextClass = class
  strict private
    FFileNo: Integer;
    FName: string;
    FMembers: TDictionary<string, TClassMember>;
    FAncestor: string;
    FAlias: string;
  public
    /// <summary>Creates it without members.</summary>
    /// <param name="pFile">The number of its file.</param>
    /// <param name="pName">Its name, lower case.</param>
    constructor Create(pFile: Integer; const pName: string);
    /// <summary>Frees the members.</summary>
    destructor Destroy; override;
    /// <summary>The type it comes from; '' = none.</summary>
    property Ancestor: string read FAncestor write FAncestor;
    /// <summary>The type it is a second name or a pointer of; '' = it is a type of its own.</summary>
    property Alias: string read FAlias write FAlias;
    /// <summary>The number of its file.</summary>
    property FileNo: Integer read FFileNo;
    /// <summary>Its name.</summary>
    property Name: string read FName;
    /// <summary>Its own members, without those of the ancestors.</summary>
    property Members: TDictionary<string, TClassMember> read FMembers;
  end;

  /// <summary>Gives the files whose types a file can use: itself, then the used units, the last one first.</summary>
  /// <param name="pFile">The number of the file.</param>
  /// <returns>The numbers.</returns>
  TFilesInReach = reference to function(pFile: Integer): TArray<Integer>;

  /// <summary>The classes of all files.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TTextClasses = class
  strict private
    FClasses: TObjectDictionary<string, TTextClass>;
    FByName: TObjectDictionary<string, TList<TTextClass>>;
    FHolders: TObjectDictionary<string, TList<TTextClass>>; { the classes that have a member of this name }
    FLinked: TDictionary<string, Boolean>; { methods of interfaces, members of helpers: they can be reached through another type }
    FReach: TFilesInReach;
    function FindMember(const pClass: TTextClass; const pName: string; out pOwner: TTextClass; out pMember: TClassMember): TClassState;
  public
    /// <summary>Creates it without classes.</summary>
    /// <param name="pReach">Answers which files a file can use.</param>
    constructor Create(const pReach: TFilesInReach);
    /// <summary>Frees the classes.</summary>
    destructor Destroy; override;
    /// <summary>Notes a class; a class that is declared twice (`TForm1 = class;`) is one.</summary>
    /// <param name="pFile">The number of its file.</param>
    /// <param name="pName">Its name.</param>
    /// <param name="pAncestor">From TypeText; '' = none, or not said here.</param>
    /// <returns>The class, owned by this object.</returns>
    function Declare(pFile: Integer; const pName, pAncestor: string): TTextClass;
    /// <summary>Notes a member.</summary>
    /// <param name="pClass">Its class.</param>
    /// <param name="pName">Its name.</param>
    /// <param name="pMember">What it is.</param>
    /// <param name="pIsLinked">True = it can be reached through another type: a method of an interface, a member of a helper.</param>
    procedure DeclareMember(const pClass: TTextClass; const pName: string; const pMember: TClassMember; pIsLinked: Boolean);
    /// <summary>The class a type means.</summary>
    /// <param name="pType">The type at its place.</param>
    /// <param name="pClass">The class when the result is csKnown.</param>
    /// <returns>csLibrary also for a list.</returns>
    function Find(const pType: TTypeAt; out pClass: TTextClass): TClassState;
    /// <summary>The type of a member, also of one that an ancestor declares.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pName">The member, lower case.</param>
    /// <param name="pType">Its type; Text = '' when it has none.</param>
    /// <returns>True = the member is there.</returns>
    function MemberType(const pClass: TTextClass; const pName: string; out pType: TTypeAt): Boolean;
    /// <summary>The name of a member for TTextWays.</summary>
    /// <param name="pClass">The class of the object.</param>
    /// <param name="pName">The member, lower case.</param>
    /// <param name="pKey">`file.class` of the class that declares it first, when the result is csKnown.</param>
    /// <returns>csLibrary = no class of the files declares it; csUnknown = it can be reached through several types.</returns>
    function KeyOf(const pClass: TTextClass; const pName: string; out pKey: string): TClassState;
    /// <summary>The keys of all classes with a member of this name.</summary>
    /// <param name="pName">The member, lower case.</param>
    /// <returns>As KeyOf, each once; nil = none.</returns>
    function KeysOfAll(const pName: string): TArray<string>;
  end;

/// <summary>The name of a type without what it does not need here.</summary>
/// <param name="pSource">The type as it stands in the source.</param>
/// <returns>Lower case, without its unit, type parameters and ^; [] behind it for each `array of`, TArray, TList and TObjectList around it; ''
/// for a type without a name.</returns>
/// <remarks>Pure.</remarks>
function TypeText(const pSource: string): string;

const
  /// <summary>Behind the name of a type: a list of them. Behind an expression: one item of it.</summary>
  LIST_MARK = '[]';

implementation

uses
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.NameRegEx;

const
  MOST_PARENTS = 30; { a class that is its own ancestor in wrong code }

function TypeText(const pSource: string): string;
const
  LIST_TYPE = '^(?:packed )?(?:array ?(?:\[[^\]]*\])? ?of (.+)|(?:[\w.]+\.)?(?:tarray|tlist|tobjectlist|ilist|ienumerable) ?<(.+)>)$';
begin
  Result:= LowerCase(TRegEx.Replace(TRegEx.Replace(pSource, '\{[^}]*\}|//[^\r\n]*', ' '), '\s+', ' ')).Trim;
  var Depth:= 0;
  var ListType:= TRegEx.Create(LIST_TYPE);
  var Match:= ListType.Match(Result);
  while Match.Success do
  begin
    Inc(Depth);
    Result:= (if Match.Groups[1].Value <> '' then Match.Groups[1].Value else Match.Groups[2].Value).Trim;
    Match:= ListType.Match(Result);
  end;
  Match:= TRegEx.Match(Result, '^(?:class of |type )?\^? ?&?(?:\w+\.)*&?(\w+) ?(?:<.*>)?$');
  Result:= if Match.Success then Match.Groups[1].Value + DupeString(LIST_MARK, Depth) else '';
end;

{ ---------- TTypeAt ---------- }

class function TTypeAt.Make(pFile: Integer; const pText: string): TTypeAt;
begin
  Result.FileNo:= pFile;
  Result.Text:= pText;
end;

{ ---------- TTextClass ---------- }

constructor TTextClass.Create(pFile: Integer; const pName: string);
begin
  inherited Create;
  FFileNo:= pFile;
  FName:= pName;
  FMembers:= TDictionary<string, TClassMember>.Create;
end;

destructor TTextClass.Destroy;
begin
  FMembers.Free;
  inherited;
end;

{ ---------- TTextClasses ---------- }

constructor TTextClasses.Create(const pReach: TFilesInReach);
begin
  inherited Create;
  FReach:= pReach;
  FClasses:= TObjectDictionary<string, TTextClass>.Create([doOwnsValues]);
  FByName:= TObjectDictionary<string, TList<TTextClass>>.Create([doOwnsValues]);
  FHolders:= TObjectDictionary<string, TList<TTextClass>>.Create([doOwnsValues]);
  FLinked:= TDictionary<string, Boolean>.Create;
end;

destructor TTextClasses.Destroy;
begin
  FLinked.Free;
  FHolders.Free;
  FByName.Free;
  FClasses.Free;
  inherited;
end;

function KeyText(pFile: Integer; const pName: string): string;
begin
  Result:= Format('%d.%s', [pFile, pName]);
end;

procedure AddTo(const pLists: TObjectDictionary<string, TList<TTextClass>>; const pName: string; const pClass: TTextClass);
var
  List: TList<TTextClass>;
begin
  if not pLists.TryGetValue(pName, List) then
  begin
    List:= TList<TTextClass>.Create;
    pLists.Add(pName, List);
  end;
  List.Add(pClass);
end;

function TTextClasses.Declare(pFile: Integer; const pName, pAncestor: string): TTextClass;
begin
  var Name:= LowerCase(pName);
  if not FClasses.TryGetValue(KeyText(pFile, Name), Result) then
  begin
    Result:= TTextClass.Create(pFile, Name);
    FClasses.Add(KeyText(pFile, Name), Result);
    AddTo(FByName, Name, Result);
  end;
  if pAncestor <> '' then
    Result.Ancestor:= pAncestor;
end;

procedure TTextClasses.DeclareMember(const pClass: TTextClass; const pName: string; const pMember: TClassMember; pIsLinked: Boolean);
begin
  var Name:= LowerCase(pName);
  if not pClass.Members.ContainsKey(Name) then
  begin
    pClass.Members.Add(Name, pMember);
    AddTo(FHolders, Name, pClass);
  end;
  if pIsLinked then
    FLinked.AddOrSetValue(Name, True);
end;

function TTextClasses.Find(const pType: TTypeAt; out pClass: TTextClass): TClassState;
const
  MOST_NAMES = 8; { a second name of itself in wrong code }
var
  All: TList<TTextClass>;
begin
  pClass:= nil;
  var Place:= pType;
  for var I:= 1 to MOST_NAMES do
  begin
    if Place.Text = '' then
      Exit(csUnknown);
    if Place.Text.EndsWith(LIST_MARK) or not FByName.TryGetValue(Place.Text, All) then
      Exit(csLibrary);
    for var FileNo in FReach(Place.FileNo) do
      if FClasses.TryGetValue(KeyText(FileNo, Place.Text), pClass) then
        Break;
    if not Assigned(pClass) then
      if All.Count = 1 then
        pClass:= All[0]
      else
        Exit(csUnknown);
    if pClass.Alias = '' then
      Exit(csKnown);
    Place:= TTypeAt.Make(pClass.FileNo, pClass.Alias);
    pClass:= nil;
  end;
  Result:= csUnknown;
end;

{ The nearest class that declares it, from pClass upwards. }
function TTextClasses.FindMember(const pClass: TTextClass; const pName: string; out pOwner: TTextClass; out pMember: TClassMember): TClassState;
begin
  pOwner:= pClass;
  pMember:= Default(TClassMember);
  for var I:= 1 to MOST_PARENTS do
  begin
    if pOwner.Members.TryGetValue(pName, pMember) then
      Exit(csKnown);
    if pOwner.Ancestor = '' then
      Exit(csLibrary);
    Result:= Find(TTypeAt.Make(pOwner.FileNo, pOwner.Ancestor), pOwner);
    if Result <> csKnown then
      Exit;
  end;
  Result:= csUnknown;
end;

function TTextClasses.MemberType(const pClass: TTextClass; const pName: string; out pType: TTypeAt): Boolean;
var
  Owner: TTextClass;
  Member: TClassMember;
begin
  Result:= FindMember(pClass, pName, Owner, Member) = csKnown;
  pType:= if Result then TTypeAt.Make(Owner.FileNo, Member.TypeName) else TTypeAt.Make(0, '');
end;

function TTextClasses.KeyOf(const pClass: TTextClass; const pName: string; out pKey: string): TClassState;
var
  Owner, Upper, Above: TTextClass;
  Member, MemberAbove: TClassMember;
begin
  pKey:= '';
  Result:= FindMember(pClass, pName, Owner, Member);
  if Result <> csKnown then
    Exit(if FLinked.ContainsKey(pName) then csUnknown else Result);
  if Member.IsMethod then
  begin
    if FLinked.ContainsKey(pName) then
      Exit(csUnknown);
    { an overridden method is one with the first of its name }
    for var I:= 1 to MOST_PARENTS do
    begin
      if not Member.IsOverride or (Owner.Ancestor = '') or (Find(TTypeAt.Make(Owner.FileNo, Owner.Ancestor), Upper) <> csKnown) or
        (FindMember(Upper, pName, Above, MemberAbove) <> csKnown) then
        Break;
      Owner:= Above;
      Member:= MemberAbove;
    end;
    if Member.IsOverride then
      Exit(csUnknown); { the first one stands in a library }
  end;
  pKey:= KeyText(Owner.FileNo, Owner.Name);
end;

function TTextClasses.KeysOfAll(const pName: string): TArray<string>;
var
  Holders: TList<TTextClass>;
begin
  Result:= nil;
  if FHolders.TryGetValue(pName, Holders) then
    for var One in Holders do
      Result:= Result + [KeyText(One.FileNo, One.Name)];
end;

end.
