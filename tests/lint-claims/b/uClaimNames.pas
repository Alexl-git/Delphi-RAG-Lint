unit uClaimNames;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  System.SysUtils;

const
  max_items = 5; //~T:const-name
  maxRows = 6; //~V:const-name
  defaultTitle: string = 'x'; //~V:const-name
  MaxColumns = 7; //~N:const-name
  MAX_CELLS = 8; //~N:const-name

type
  Customer = class //~T:class-name
  public
    procedure Load;
  end;

  OrderList = class(TStringList) //~V#:class-name
  end;

  tinvoice = class(TPersistent) //~V#:class-name
  end;

  TOrder = class //~N:class-name
  public
    procedure Load;
  end;

  Printer = interface //~T:interface-name
    ['{7E1DF2A4-55B6-4C2C-8B7E-5A6C8D9E0F11}']
    procedure Print;
  end;

  TPrinter = interface(IInterface) //~V:interface-name
    ['{7E1DF2A4-55B6-4C2C-8B7E-5A6C8D9E0F12}']
    procedure Print;
  end;

  PrinterIntf = interface //~V:interface-name
    ['{7E1DF2A4-55B6-4C2C-8B7E-5A6C8D9E0F13}']
    procedure Print;
  end;

  IPrinter = interface //~N:interface-name
    ['{7E1DF2A4-55B6-4C2C-8B7E-5A6C8D9E0F14}']
    procedure Print;
  end;

  Point3 = record //~T:record-name
    X, Y, Z: Integer;
  end;

  size_info = packed record //~V:record-name
    Width: Word;
  end;

  Pair<T> = record //~V:record-name
    First, Second: T;
  end;

  TPoint3 = record //~N:record-name
    X, Y, Z: Integer;
  end;

  Color = (clrRed, clrGreen); //~T:enum-name
  weekday = (wkMon, wkTue); //~V:enum-name
  Levels = (Low1 = 1, High1 = 9); //~V:enum-name
  TColorKind = (ckRed, ckGreen); //~N:enum-name

  RowRef = ^TPoint3; //~T:pointer-name
  TPointRef = ^TPoint3; //~V:pointer-name
  IntPtr2 = ^Integer; //~V:pointer-name
  PPoint3 = ^TPoint3; //~N:pointer-name

  EBadBase = class(Exception);

  TBadInput = class(Exception); //~T:exception-name
  InputError = class(EConvertError); //~V#:exception-name
  TLateError = class(EBadBase) //~V*:exception-name
  end;
  EBadInput = class(Exception); //~N:exception-name

  TTable = class(TCustomAttribute) //~T:attribute-name
  end;
  TColumnAttr = class(TCustomAttribute) //~V:attribute-name
  public
    constructor Create(const pName: string);
  end;
  ColumnAttribute = class(TCustomAttribute) //~N:attribute-name
  end;

  TStringTools = class helper for TStringList //~T:helper-name
    function Longest: Integer;
  end;
  TIntegerExt = record helper for Integer //~V:helper-name
    function Twice: Integer;
  end;
  TWordHelper = record helper for Word //~N:helper-name
    function Twice: Integer;
  end;

  TFields = class
  private
    Total: Integer; //~T:field-name
    fName: string; //~G:field-name
    m_Size: Integer; //~V:field-name
    FCount: Integer; //~N:field-name
  strict private
    first, second: Integer; //~V:field-name
  public
    function Sum: Integer;
  end;

procedure load_all; //~T:routine-name
procedure saveAll; //~V:routine-name
procedure LoadAll; //~N:routine-name

implementation

var
  row_count: Integer; //~G:global-name
  lastName: string; //~G:global-name
  RowCount: Integer; //~N:global-name

procedure Customer.Load;
begin
end;

procedure TOrder.Load;
begin
end;

constructor TColumnAttr.Create(const pName: string);
begin
  inherited Create;
end;

function TStringTools.Longest: Integer;
begin
  Result:= Count;
end;

function TIntegerExt.Twice: Integer;
begin
  Result:= Self * 2;
end;

function TWordHelper.Twice: Integer;
begin
  Result:= Self * 2;
end;

function TFields.Sum: Integer;
begin
  Result:= Total + m_Size + FCount + first + second + Length(fName);
end;

procedure load_all;
var
  line_no: Integer; //~T:local-name
  lineCount: Integer; //~V:local-name
  LineTotal: Integer; //~N:local-name
begin
  line_no:= 1;
  linecount:= 2; //~T:mixed-case
  LineTotal:= line_no + lineCount;
  if linetotal > 2 then //~V:mixed-case
    LOADALL; //~V*:mixed-case
  LineTotal:= LineTotal + 1; //~N:mixed-case
  row_count:= LineTotal;
end;

procedure saveAll;
begin
  RowCount:= 1;
  lastName:= 'x';
end;

procedure LoadAll;
begin
  saveAll;
end;

procedure ShortNames;
var
  a: Integer; //~T:short-name
  xy: Integer; //~V:short-name
  Amount: Integer; //~N:short-name
begin
  a:= 1;
  xy:= a;
  Amount:= xy;
  RowCount:= Amount;
end;

procedure ShortParam(q: Integer); //~V:short-name
begin
  RowCount:= q;
end;

Procedure UpperWords; //~T:keyword-case
BEGIN //~V:keyword-case
  if RowCount > 1 THEN //~V:keyword-case
    RowCount:= RowCount Div 2; //~V:keyword-case
  if RowCount > 1 then //~N:keyword-case
    RowCount:= 0;
end;

initialization
  UpperWords;
  ShortNames;
  ShortParam(1);

end.
