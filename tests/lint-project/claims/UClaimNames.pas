unit UClaimNames;

interface

uses
  System.SysUtils;

type
  Shape = class // HIT type-prefix type-name-prefix
  public
    FillColor: Integer; // HIT field-is-public public-field
    procedure Draw;
  end;

  Corner = record // HIT type-prefix type-name-prefix
    X, Y: Integer;
  end;

  ShapeKind = (skRound, skSquare); // SILENT type-prefix type-name-prefix

  TShapeGood = class // OK type-prefix
  private
    FEdge: Integer; // OK field-not-private
    width: Integer; // HIT field-prefix field-name-prefix
    Owner: TObject; // HIT field-prefix field-name-prefix
    sTitle: string; // HIT field-prefix field-name-prefix
    FTop: Integer; // OK field-prefix
  protected
    FShared: Integer; // SILENT field-not-private public-field
  public
    FOpen: Integer; // HIT field-not-private public-field
    procedure SetAll;
    property Edge: Integer read FEdge write FEdge; // OK property-field-prefix
    property WidthValue: Integer read width write width;
    property Title: string read sTitle write sTitle;
  end;

  TShapeStore = class
  private
    amount: Integer; // HIT property-field-prefix field-name-prefix
    mRate: Integer; // HIT property-field-prefix field-name-prefix
    Total_: Integer; // HIT property-field-prefix field-name-prefix
    FKept: Integer; // OK field-is-public
  public
    Visible: Boolean; // HIT field-is-public public-field
  published
    property Amount2: Integer read amount write amount;
    property Rate: Integer read mRate write mRate;
    property Total: Integer read Total_ write Total_;
    property Kept: Integer read FKept write FKept;
  end;

  TShapeOpen = class
    Extra: Integer; // SILENT field-is-public public-field
  end;

  EBadBase = class(Exception);
  BadInput = class(Exception); // HIT exception-prefix type-name-prefix
  TBadInput = class(Exception) // HIT exception-prefix type-name-prefix
  end;
  TBadFormat = class(EBadBase); // HITX exception-prefix type-name-prefix
  EBadInput = class(Exception); // OK exception-prefix

  CornerPtr = ^Corner; // HIT pointer-prefix type-name-prefix
  TCornerPtr = ^Corner; // HIT pointer-prefix type-name-prefix
  IntRef = ^Integer; // HIT pointer-prefix type-name-prefix
  PCorner = ^Corner; // OK pointer-prefix

  Drawable = interface // HIT interface-prefix type-name-prefix
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7B01}']
  end;
  TDrawable = interface // HIT interface-prefix type-name-prefix
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7B02}']
  end;
  DrawableEx = interface(IInterface) // HIT interface-prefix type-name-prefix
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7B03}']
  end;
  IDrawable = interface // OK interface-prefix
    ['{0D5B6B0A-3C0F-4E4C-9B0A-9D0A6E1B7B04}']
  end;

procedure DeclaredForward; forward; // SILENT forward-in-interface unneeded-forward-declaration
function DeclaredForwardFunc(pValue: Integer): Integer; forward; // SILENT forward-in-interface unneeded-forward-declaration
procedure DeclaredForward2(); forward; // SILENT forward-in-interface unneeded-forward-declaration
procedure DeclaredPlain; // OK forward-in-interface
procedure EmptyBrackets(); // HIT empty-parameter-list empty-argument-list
function OldStyleResult(pValue: Integer): Integer;

implementation

uses
  System.Classes;

type
  TBoxRec = record
    Title: string;
    Left, Top: Integer;
  end;

var
  GSink: Integer = 0;
  Title: string;
  read: Integer; // SILENT name-like-keyword reserved-word-identifier
  Message: string; // SILENT name-like-keyword reserved-word-identifier
  name: string; // SILENT name-like-keyword reserved-word-identifier
  &Type: Integer; // SILENT name-like-keyword reserved-word-identifier
  Amount: Integer; // OK name-like-keyword

procedure Keep(pValue: Integer);
begin
  GSink := GSink + pValue;
end;

function Bump(pBy: Integer): Integer;
begin
  Inc(GSink, pBy);
  Result := GSink;
end;

{ Shape }

procedure Shape.Draw;
begin
  Inc(FillColor);
end;

{ TShapeGood }

procedure TShapeGood.SetAll;
var
  FEdge: Integer; // HIT local-hides-member local-shadows-field
  Edge: Integer; // SILENT local-hides-member local-shadows-field
  width: Integer; // HIT local-hides-member local-shadows-field
  Free1: Integer; // OK local-hides-member
begin
  FEdge := 1;
  Edge := 2;
  width := 3;
  Free1 := 4;
  Keep(FEdge + Edge + width + Free1 + FTop + FShared + FOpen);
  if Owner <> nil then
    Keep(1);
end;

procedure DeclaredForward;
begin
  Keep(1);
end;

function DeclaredForwardFunc(pValue: Integer): Integer;
begin
  Result := pValue;
end;

procedure DeclaredForward2();
begin
  Keep(2);
end;

procedure DeclaredPlain;
begin
  Keep(3);
end;

procedure EmptyBrackets();
begin
  Keep(4);
end;

function OldStyleResult(pValue: Integer): Integer;
begin
  OldStyleResult := pValue; // HIT name-as-result pascal-style-result
end;

function OldStyleIf(pValue: Integer): string;
begin
  if pValue > 1 then
    OldStyleIf := 'a' // HIT name-as-result pascal-style-result
  else
    OldStyleIf := 'b'; // HIT name-as-result pascal-style-result
end;

function NewStyle(pValue: Integer): Integer;
begin
  Result := pValue; // OK name-as-result
end;

procedure WithBodies;
var
  Box: TBoxRec;
  Second: TBoxRec;
  Left: Integer;
  List: TStringList;
begin
  Left := 1;
  Box.Top := 0;
  Second.Top := 0;
  with Box do
    Title := 'x'; // SILENT with-name-also-outside with-hides-outer-symbol
  with Box do
    Left := 2; // SILENT with-name-also-outside with-hides-outer-symbol
  with Box do
    Keep(Left); // SILENT with-name-also-outside with-hides-outer-symbol
  with Box do
    Top := 3; // OK with-name-also-outside
  with Box, Second do // HIT with-several with-multiple-items
    Top := 4;
  List := TStringList.Create;
  try
    with List, Box do // HIT with-several with-multiple-items
      Add(Title);
    with Second, List do // HIT with-several with-multiple-items
    begin
      Clear;
      Top := 1;
    end;
    with List do // OK with-several
      Clear;
  finally
    List.Free;
  end;
  Keep(Left + Box.Top + Second.Top);
  KEEP(1); // HITX spelled-in-other-case identifier-case-mismatch
  keep(box.top); // HIT spelled-in-other-case identifier-case-mismatch
  Gsink := 1; // HITX spelled-in-other-case identifier-case-mismatch
  Keep(2); // OK spelled-in-other-case
end;

procedure CallsWithoutResult(const pText: string);
var
  List: TStringList;
begin
  Bump(1); // HIT function-as-procedure function-result-ignored
  Trim(pText); // SILENT function-as-procedure discarded-effect-free-result
  IntToStr(GSink); // SILENT function-as-procedure discarded-effect-free-result
  StringReplace(pText, 'a', 'b', []); // SILENT function-as-procedure discarded-effect-free-result
  List := TStringList.Create;
  try
    List.Add(pText); // OK function-as-procedure
    Keep(Bump(1)); // OK function-as-procedure
  finally
    List.Free;
  end;
  EmptyBrackets(); // HIT empty-parameter-list empty-argument-list
  Randomize(); // HIT empty-parameter-list empty-argument-list
  EmptyBrackets; // OK empty-parameter-list
end;

procedure UnusedLocals(pValue: Integer);
var
  Never: Integer; // HIT local-never-used unused-local
  A, B: Integer; // HIT local-never-used unused-local
  NeverList: TStringList; // HIT local-never-used unused-local
  Used: Integer; // OK local-never-used
begin
  A := pValue;
  Used := A;
  Keep(Used);
end;

procedure NestedDeep(pValue: Integer);

  procedure One;

    procedure Two;

      procedure Three; // HIT nested-routines routine-nesting-depth

        procedure Four; // HIT nested-routines routine-nesting-depth
        begin
          Keep(4);
        end;

      begin
        Four;
      end;

    begin
      Three;
    end;

  begin
    Two;
  end;

begin
  One;
  Keep(pValue);
end;

procedure NestedOnce(pValue: Integer);

  procedure Inner; // SILENT nested-routines routine-nesting-depth
  begin
    Keep(pValue);
  end;

begin
  Inner;
end;

procedure NestedTwo(pValue: Integer);

  procedure First; // SILENT nested-routines routine-nesting-depth
  begin
    Keep(1);
  end;

  procedure Second;
  begin
    Keep(2);
  end;

begin
  First;
  Second;
  Keep(pValue);
end;

procedure NotNested(pValue: Integer); // OK nested-routines
begin
  Keep(pValue);
end;

procedure AsmWhole;
asm // HIT assembler inline-assembly
  nop
end;

procedure AsmBlock;
begin
  Keep(1);
  asm // HIT assembler inline-assembly
    nop
  end;
end;

function AsmFunc(pValue: Integer): Integer;
asm // HIT assembler inline-assembly
  inc eax
end;

procedure NoAsm; // OK assembler
begin
  Keep(1);
end;

initialization
  WithBodies;
  CallsWithoutResult(Title);
  UnusedLocals(read);
  NestedDeep(&Type);
  NestedOnce(Amount);
  NestedTwo(Length(Message) + Length(name));
  NotNested(NewStyle(1) + Length(OldStyleIf(1)));
  AsmWhole;
  AsmBlock;
  Keep(AsmFunc(1));
  NoAsm;

end.
