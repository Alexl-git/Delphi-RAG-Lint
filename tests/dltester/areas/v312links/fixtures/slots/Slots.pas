unit Slots;

interface

type
  TWords = array[0..3] of string;
  PWords = ^TWords;
  TGrid = array[0..1, 0..1] of string;
  TWordHelper = class helper for TObject
    function GetHelp(AIndex: Integer): string;
    property Helps[AIndex: Integer]: string read GetHelp;
  end;
  TBase = class
  protected
    function GetText(AIndex: Integer): string;
    function GetPair(ARow, ACol: Integer): string;
    property Hidden[AIndex: Integer]: string read GetText;
  public
    property Texts[AIndex: Integer]: string read GetText;
    property Pairs[ARow, ACol: Integer]: string read GetPair;
    property Items[AIndex: Integer]: string read GetText; default;
  end;
  TSlots = class(TBase)
  private
    class function GetShared(AIndex: Integer): string; static;
    function GetWords(AIndex: Integer): TArray<string>;
    function GetMark(const AName: string): Char;
    function GetNumber(AIndex: Integer): Integer;
    function GetPlain: string;
  public
    Text: string;
    List: TArray<string>;
    Fixed: TWords;
    Next: TSlots;
    class property Shared[AIndex: Integer]: string read GetShared;
    property Words[AIndex: Integer]: TArray<string> read GetWords;
    property Marks[const AName: string]: Char read GetMark;
    property Numbers[AIndex: Integer]: Integer read GetNumber;
    property Plain: string read GetPlain;
    property Hidden;
    function Name: string;
    function Self2: TSlots;
    procedure Go(AOther: TSlots; const AText: string; I: Integer);
  end;
  ISlots = interface
    function GetText(AIndex: Integer): string;
    property Texts[AIndex: Integer]: string read GetText;
  end;
  TRow = record
    Text: string;
    function GetText(AIndex: Integer): string;
    property Texts[AIndex: Integer]: string read GetText;
    property Items[AIndex: Integer]: string read GetText; default;
  end;
  PRow = ^TRow;
  TOut = class
    class procedure Put(const AText: string); overload; static;
    class procedure Put(AMark: Char); overload; static;
    class procedure Put(ANumber: Integer); overload; static;
    class procedure Put(const AList: TArray<string>); overload; static;
  end;

procedure Run(const AFace: ISlots);

implementation

var
  Lines: TArray<string>;

class procedure TOut.Put(const AText: string);
begin
  Writeln('text');
end;

class procedure TOut.Put(AMark: Char);
begin
  Writeln('mark');
end;

class procedure TOut.Put(ANumber: Integer);
begin
  Writeln('number');
end;

class procedure TOut.Put(const AList: TArray<string>);
begin
  Writeln('list');
end;

function TWordHelper.GetHelp(AIndex: Integer): string;
begin
  Result:= 'ab';
end;

function TBase.GetText(AIndex: Integer): string;
begin
  Result:= 'ab';
end;

function TBase.GetPair(ARow, ACol: Integer): string;
begin
  Result:= 'ab';
end;

class function TSlots.GetShared(AIndex: Integer): string;
begin
  Result:= 'ab';
end;

function TSlots.GetWords(AIndex: Integer): TArray<string>;
begin
  Result:= ['ab', 'cd'];
end;

function TSlots.GetMark(const AName: string): Char;
begin
  Result:= 'a';
end;

function TSlots.GetNumber(AIndex: Integer): Integer;
begin
  Result:= 1;
end;

function TSlots.GetPlain: string;
begin
  Result:= 'ab';
end;

function TSlots.Name: string;
begin
  Result:= 'ab';
end;

function TSlots.Self2: TSlots;
begin
  Result:= Self;
end;

function TRow.GetText(AIndex: Integer): string;
begin
  Result:= 'ab';
end;

procedure TSlots.Go(AOther: TSlots; const AText: string; I: Integer);
var
  Grid: TGrid;
  Nest: array of array of string;
  Ptr : PWords;
  Row : TRow;
  RowP: PRow;
  Rows: array of TRow;
  Mark: PChar;
begin
  SetLength(Nest, 2, 2);
  SetLength(Rows, 2);
  Nest[1, 1]:= 'ab';
  Grid[1, 1]:= 'ab';
  Row.Text:= 'ab';
  Rows[1]:= Row;
  RowP:= @Row;
  Ptr:= @Fixed;
  Mark:= PChar(AText);
  TOut.Put(AOther.Texts[I]); // slot-property
  TOut.Put(AOther.Texts[I + 1]); // slot-property-sum
  TOut.Put(AOther[I]); // slot-default
  TOut.Put(Texts[I]); // slot-own
  TOut.Put(Self.Texts[I]); // slot-self
  TOut.Put(Self[I]); // slot-self-default
  TOut.Put(AOther.Next.Texts[I]); // slot-chain
  TOut.Put(AOther.Self2.Texts[I]); // slot-behind-function
  TOut.Put(AOther.Self2[I]); // slot-default-of-result
  TOut.Put(AOther.Self2()[I]); // slot-default-of-call
  TOut.Put(AOther.Texts[I][1]); // slot-then-character
  TOut.Put(AOther[I][1]); // slot-default-then-character
  TOut.Put(AOther.Pairs[I, 1]); // slot-two-indexes
  TOut.Put(Pairs[I, 1]); // slot-two-indexes-own
  TOut.Put(AOther.Pairs[I, 1][1]); // slot-two-indexes-then-character
  TOut.Put(TSlots.Shared[I]); // slot-class-property
  TOut.Put(Shared[I]); // slot-class-property-own
  TOut.Put(AOther.Shared[I]); // slot-class-property-of-value
  TOut.Put(AOther.Words[I]); // slot-list
  TOut.Put(Words[I]); // slot-list-own
  TOut.Put(AOther.Words[I][1]); // slot-list-element
  TOut.Put(AOther.Words[I][1][1]); // slot-list-character
  TOut.Put(AOther.Marks['a']); // slot-mark
  TOut.Put(AOther.Numbers[I]); // slot-number
  TOut.Put(AOther.Hidden[I]); // slot-published-again
  TOut.Put(Hidden[I]); // slot-published-again-own
  TOut.Put(AOther.Helps[I]); // slot-of-helper
  TOut.Put(Helps[I]); // slot-of-helper-own
  TOut.Put(Row.Texts[I]); // slot-record
  TOut.Put(Row[I]); // slot-record-default
  TOut.Put(RowP.Texts[I]); // slot-pointer
  TOut.Put(RowP^.Texts[I]); // slot-dereferenced
  TOut.Put(Rows[1].Texts[I]); // slot-element
  TOut.Put(Rows[1][I]); // slot-element-default
  TOut.Put((AOther as TSlots).Texts[I]); // slot-cast
  TOut.Put(TSlots(AOther).Texts[I]); // slot-hard-cast
  TOut.Put(AText[I]); // character-parameter
  TOut.Put(Text[I]); // character-field
  TOut.Put(AOther.Text[I]); // character-field-of-value
  TOut.Put(Plain[I]); // character-plain-property
  TOut.Put(AOther.Plain[I]); // character-plain-property-of-value
  TOut.Put(AOther.Name[I]); // character-of-result
  TOut.Put(AOther.Name()[I]); // character-of-call
  TOut.Put(Name[I]); // character-of-own-result
  TOut.Put(Row.Text[I]); // character-record-field
  TOut.Put(RowP^.Text[I]); // character-behind-pointer
  TOut.Put(Mark[0]); // character-of-pointer
  TOut.Put(List[0]); // element-field
  TOut.Put(AOther.List[0]); // element-field-of-value
  TOut.Put(List[0][1]); // element-character
  TOut.Put(List[0, 1]); // element-character-comma
  TOut.Put(Fixed[1]); // element-fixed
  TOut.Put(Fixed[1, 1]); // element-fixed-character
  TOut.Put(Grid[1, 1]); // grid-cell
  TOut.Put(Grid[1][1]); // grid-cell-twice
  TOut.Put(Grid[1, 1, 1]); // grid-character
  TOut.Put(Nest[1, 1]); // nest-cell
  TOut.Put(Nest[1][1]); // nest-cell-twice
  TOut.Put(Nest[1]); // nest-row
  TOut.Put(Nest[1, 1, 1]); // nest-character
  TOut.Put(Ptr[1]); // pointer-element
  TOut.Put(Ptr^[1]); // pointer-element-dereferenced
  TOut.Put(Ptr[1, 1]); // pointer-character
  TOut.Put(Lines[0]); // element-unit
  TOut.Put(Lines[0, 1]); // element-unit-character
  with AOther do
  begin
    TOut.Put(Texts[I]); // with-slot
    TOut.Put(Text[I]); // with-character
    TOut.Put(Pairs[I, 1]); // with-two-indexes
    TOut.Put(Words[I]); // with-list
    TOut.Put(List[0]); // with-element
  end;
  with Row do
  begin
    TOut.Put(Texts[I]); // with-record-slot
    TOut.Put(Text[I]); // with-record-character
  end;
end;

procedure Run(const AFace: ISlots);
begin
  Lines:= ['ab', 'cd'];
  if AFace <> nil then TOut.Put(AFace.Texts[1]); // slot-interface
  var One: TSlots:= TSlots.Create;
  One.Text:= 'ab';
  One.List:= ['ab', 'cd'];
  One.Fixed[1]:= 'ab';
  One.Next:= One;
  One.Go(One, 'ab', 1);
  One.Free;
end;

end.
