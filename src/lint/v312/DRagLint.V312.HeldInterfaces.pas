unit DRagLint.V312.HeldInterfaces;

/// <summary>2.12: which interfaces a field of a given type keeps alive. Asked by interface-reference-cycle.</summary>

interface

/// <summary>The interface names a field of this type holds strong references to: the interface itself, the elements of an array and
/// the type arguments of a container.</summary>
/// <param name="ATypeText">The type as the source writes it, comments and line breaks allowed.</param>
/// <param name="AElements">Those of the result that are elements of an array or a container.</param>
/// <returns>Lower case, each with the qualifier the source gives it ('uapi.ifoo'); nil when the type holds none.</returns>
/// <remarks>A name is an interface by the I prefix convention. A container is a generic type whose name ends as those of the RTL and of
/// Spring do (List, Dictionary, Queue, Stack, Set, ...); the arguments of any other generic type (TFunc, IComparer, Weak) are not held. Pure;
/// thread-safe.</remarks>
function HeldInterfacesOf(const ATypeText: string; out AElements: TArray<string>): TArray<string>;

/// <summary>The name a type reference starts with, without its type arguments.</summary>
/// <param name="ATypeText">The type as the source writes it.</param>
/// <returns>'uApi.IFoo' for 'uApi.IFoo&lt;T&gt;', '' when the text starts with no name.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function QualifiedNameOf(const ATypeText: string): string;

/// <summary>Whether the last part of a name follows the I prefix convention.</summary>
/// <param name="AName">A name, qualified or not.</param>
/// <returns>True for 'IFoo' and 'uApi.IFoo', False for 'Item' and 'TFoo'.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function HasInterfaceName(const AName: string): Boolean;

/// <summary>Whether a class with this ancestor list is not counted by references: a form, a frame, a data module, a component.</summary>
/// <param name="AParent">The first name of the ancestor list.</param>
/// <returns>True for the well-known roots and for a name that ends in Form, Frame or DataModule. An interface reference to such an object
/// does not keep it alive.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function IsUncountedParent(const AParent: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils
  ;

const
  WORD_ARRAY  = 'array';
  WORD_OF     = 'of';
  WORD_PACKED = 'packed';
  { how the name of a type ends that keeps its elements }
  CONTAINER_ENDS: array[0..13] of string = ('List', 'Dictionary', 'Array', 'Stack', 'Queue', 'Deque', 'Set', 'Map', 'Collection', 'Pair', 'Vector',
    'Bag', 'Bucket', 'Lookup');

type
  { Reads one type reference from left to right. }
  TTypeText = record
  private
    FText: string;
    FAt  : Integer;
    FElements: TArray<string>;
    procedure SkipBlank;
    function NextWord: string;
    function Accept(AChar: Char): Boolean;
    procedure SkipIndex;
    procedure Read(AHeld, AElement: Boolean; var ANames: TArray<string>);
  end;

procedure TTypeText.SkipBlank;

  procedure SkipTo(const AEnd: string);
  begin
    var Stop: Integer:= PosEx(AEnd, FText, FAt);
    FAt:= if Stop = 0 then Length(FText) + 1 else Stop + Length(AEnd);
  end;

begin
  while FAt <= Length(FText) do
    if FText[FAt] <= ' ' then Inc(FAt)
    else if FText[FAt] = '{' then SkipTo('}')
    else if Copy(FText, FAt, 2) = '(*' then SkipTo('*)')
    else if Copy(FText, FAt, 2) = '//' then SkipTo(#10)
    else Exit;
end;

{ The next name; '' when something else stands there. }
function TTypeText.NextWord: string;
begin
  SkipBlank;
  var First: Integer:= FAt;
  while (FAt <= Length(FText)) and (CharInSet(FText[FAt], ['A'..'Z', 'a'..'z', '0'..'9', '_', '&']) or (FText[FAt] > #127)) do Inc(FAt);
  Result:= Copy(FText, First, FAt - First).Replace('&', '');
end;

function TTypeText.Accept(AChar: Char): Boolean;
begin
  SkipBlank;
  Result:= (FAt <= Length(FText)) and (FText[FAt] = AChar);
  if Result then Inc(FAt);
end;

{ The [0..3] of an array type. }
procedure TTypeText.SkipIndex;
begin
  if not Accept('[') then Exit;
  var Depth: Integer:= 1;
  while (Depth > 0) and (FAt <= Length(FText)) do
  begin
    case FText[FAt] of
      '[': Inc(Depth);
      ']': Dec(Depth);
    end;
    Inc(FAt);
  end;
end;

{ One type; its interface goes to ANames when AHeld. Ends behind the type arguments. }
procedure TTypeText.Read(AHeld, AElement: Boolean; var ANames: TArray<string>);
begin
  var Name: string:= NextWord;
  if SameText(Name, WORD_PACKED) then Name:= NextWord;
  while SameText(Name, WORD_ARRAY) do
  begin
    AElement:= True;
    SkipIndex;
    if not SameText(NextWord, WORD_OF) then Exit;
    Name:= NextWord;
  end;
  if Name = '' then Exit;
  var Leaf: string:= Name;
  while Accept('.') do
  begin
    Leaf:= NextWord;
    Name:= Name + '.' + Leaf;  // dl:ok concat-in-loop@1859 -- REVIEWED 2026-12-28: a unit name has a few parts
  end;
  if AHeld and HasInterfaceName(Leaf) then
  begin
    ANames:= ANames + [LowerCase(Name)];
    if AElement then FElements:= FElements + [LowerCase(Name)];
  end;
  if not Accept('<') then Exit;
  var Keeps: Boolean:= AHeld and not ContainsText(Leaf, 'Weak');
  if Keeps then
  begin
    Keeps:= False;
    for var Ending: string in CONTAINER_ENDS do Keeps:= Keeps or EndsText(Ending, Leaf);
  end;
  repeat
    Read(Keeps, True, ANames);
  until not Accept(',');
  Accept('>');
end;

function HeldInterfacesOf(const ATypeText: string; out AElements: TArray<string>): TArray<string>;
begin
  Result:= nil;
  AElements:= nil;
  var Reader: TTypeText;
  Reader.FText:= ATypeText;
  Reader.FAt:= 1;
  Reader.FElements:= nil;
  Reader.Read(True, False, Result);
  AElements:= Reader.FElements;
end;

function QualifiedNameOf(const ATypeText: string): string;
begin
  var Reader: TTypeText;
  Reader.FText:= ATypeText;
  Reader.FAt:= 1;
  Result:= Reader.NextWord;
  while (Result <> '') and Reader.Accept('.') do
    Result:= Result + '.' + Reader.NextWord;  // dl:ok concat-in-loop@ebf3 -- REVIEWED 2026-12-28: a unit name has a few parts
end;

function IsUncountedParent(const AParent: string): Boolean;
begin
  var Leaf: string:= Copy(AParent, LastDelimiter('.', AParent) + 1, MaxInt);
  Result:= MatchText(Leaf, ['TComponent', 'TInterfacedPersistent', 'TControl', 'TWinControl', 'TCustomControl', 'TGraphicControl', 'TPanel'])
    or EndsText('Form', Leaf) or EndsText('Frame', Leaf) or EndsText('DataModule', Leaf);
end;

function HasInterfaceName(const AName: string): Boolean;
begin
  var Leaf: string:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
  Result:= (Length(Leaf) >= 2) and (Leaf[1] = 'I') and CharInSet(Leaf[2], ['A'..'Z']);
end;

end.
