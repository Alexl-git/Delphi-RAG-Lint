unit uMicColumnValues;

{ Written by drag-lint (repo gen-orm / gen-dataservice / update-orm) when a generated unit uses it, and kept when it exists.
  FireDAC stores a number its column cannot hold as another one, without an error, and reads a DECFLOAT value Firebird writes with an
  exponent (1E-7) as digits that mean nothing. The generated Load and Save go through the functions here instead. }

interface

uses
  Data.DB,
  Data.FmtBcd,
  FireDAC.Comp.Client;

/// <summary>A value as a NUMERIC, DECIMAL or INT128 column stores it.</summary>
/// <param name="pValue">The value.</param>
/// <param name="pColumn">The column the error names.</param>
/// <param name="pLargest">The largest number of the column with all its digits behind the point; the smallest one is one unit further
/// from 0: 327.67 stands for -327.68 .. 327.67.</param>
/// <returns>pValue rounded to the digits of pLargest behind the point, half away from zero, as Firebird rounds.</returns>
/// <exception cref="ERangeError">The rounded value does not fit into the column.</exception>
function FitBcd(const pValue: TBcd; const pColumn, pLargest: string): TBcd;

/// <summary>A value of a FLOAT column.</summary>
/// <param name="pValue">The value.</param>
/// <param name="pColumn">The column the error names.</param>
/// <returns>pValue.</returns>
/// <exception cref="ERangeError">pValue is a number larger than any FLOAT.</exception>
function FitSingle(pValue: Double; const pColumn: string): Double;

/// <summary>A value as a DECFLOAT(16) column stores it.</summary>
/// <param name="pValue">The value.</param>
/// <param name="pColumn">The column the error names.</param>
/// <returns>pValue rounded to 16 significant digits, half away from zero, as Firebird rounds.</returns>
/// <exception cref="ERangeError">The rounded value has more than 60 digits before or behind the point; FireDAC writes a longer text
/// behind the end of its buffer.</exception>
function FitDec16(const pValue: TBcd; const pColumn: string): TBcd;

/// <summary>A value as a DECFLOAT(34) column stores it.</summary>
/// <param name="pValue">The value.</param>
/// <param name="pColumn">The column the error names.</param>
/// <returns>pValue rounded to 34 significant digits, half away from zero, as Firebird rounds.</returns>
/// <exception cref="ERangeError">As FitDec16.</exception>
function FitDec34(const pValue: TBcd; const pColumn: string): TBcd;

/// <summary>Refuses a text an OCTETS column cannot store: it takes one byte per character of the ANSI code page.</summary>
/// <param name="pValue">The text.</param>
/// <param name="pColumn">The column the error names.</param>
/// <exception cref="ERangeError">pValue has a character outside the code page.</exception>
procedure CheckAnsi(const pValue, pColumn: string);

/// <summary>The value of a DECFLOAT column that was selected as text.</summary>
/// <param name="pField">The field, CAST(.. AS VARCHAR(42)) in the query.</param>
/// <returns>The value; 0 when the column is NULL.</returns>
/// <exception cref="ERangeError">A TBcd cannot hold the value: more than 60 digits before or behind the point, NaN or infinity.</exception>
function DecFloatToBcd(pField: TField): TBcd;

/// <summary>Clears the status object FireDAC keeps for the conversions of a Firebird connection. FireDAC does not do it itself: after
/// one value it could not convert every later statement of the connection fails with the same message.</summary>
/// <param name="pDataBase">The connection; one that is closed or no Firebird connection is left alone.</param>
procedure ClearClientError(pDataBase: TFDCustomConnection);

implementation

uses
  System.SysUtils,
  System.Math,
  FireDAC.Stan.Consts,
  FireDAC.Phys.IBCli,
  FireDAC.Phys.IBWrapper;

const
  { FireDAC converts a TBcd in a buffer of 64 characters: sign, "0." and the end leave these }
  MAX_DIGITS = 60;

type
  { reaches the function IStatus::init, which FireDAC declares as a plain pointer }
  TClientStatus = class(IStatus)
  public
    class procedure Clear(pStatus: IStatus); static;
  end;

class procedure TClientStatus.Clear(pStatus: IStatus);
type
  TInit = procedure(pThis: IStatus); cdecl;
begin
  TInit(StatusVTable(pStatus.vTable).init)(pStatus);
end;

procedure ClearClientError(pDataBase: TFDCustomConnection);
var
  Status: IStatus;
begin
  if not pDataBase.Connected or not SameText(pDataBase.ActualDriverID, S_FD_FBId) then
    Exit;
  Status:= TIBDatabase(pDataBase.CliObj).IStatus;
  { a client library before Firebird 4 has none }
  if Assigned(Status) then
    TClientStatus.Clear(Status);
end;

function FitBcd(const pValue: TBcd; const pColumn, pLargest: string): TBcd;
var
  Largest: TBcd;
  Smallest: TBcd;
  Scale: Integer;
begin
  Largest:= StrToBcd(pLargest, TFormatSettings.Invariant);
  { every largest number ends with 7: 2 to the power of 15, 31, 63 or 127, less one }
  Smallest:= StrToBcd('-' + pLargest.Substring(0, pLargest.Length - 1) + '8', TFormatSettings.Invariant);
  Scale:= if pLargest.Contains('.') then pLargest.Length - 1 - pLargest.IndexOf('.') else 0;
  Result:= if BcdScale(pValue) > Scale then BCDRoundTo(pValue, -Scale) else pValue;
  if (BcdCompare(Result, Largest) > 0) or (BcdCompare(Result, Smallest) < 0) then
    raise ERangeError.CreateFmt('%s: %s does not fit into the column, its largest number is %s',
      [pColumn, BcdToStr(pValue, TFormatSettings.Invariant), pLargest]);
end;

function FitSingle(pValue: Double; const pColumn: string): Double;
begin
  if not IsInfinite(pValue) and not IsNan(pValue) and (Abs(pValue) > MaxSingle) then
    raise ERangeError.CreateFmt('%s: %s does not fit into a FLOAT column', [pColumn, FloatToStr(pValue, TFormatSettings.Invariant)]);
  Result:= pValue;
end;

{ pValue rounded to pDigits significant digits }
function FitDigits(const pValue: TBcd; const pColumn: string; pDigits: Integer): TBcd;
var
  Digits: string;
  Point: Integer;
begin
  Result:= pValue;
  Digits:= BcdToStr(pValue, TFormatSettings.Invariant).TrimLeft(['-', '0']);
  Point:= Digits.IndexOf('.');
  if Point < 0 then
    Point:= Digits.Length;
  { below 1: the zeros behind the point do not count }
  if Point = 0 then
    Point:= Digits.Substring(1).TrimLeft(['0']).Length - Digits.Length + 1;
  if BcdScale(pValue) > pDigits - Point then
    Result:= BCDRoundTo(pValue, Point - pDigits);
  if (Point > MAX_DIGITS) or (BcdScale(Result) > MAX_DIGITS) then
    raise ERangeError.CreateFmt('%s: %s does not fit into the column', [pColumn, BcdToStr(pValue, TFormatSettings.Invariant)]);
end;

function FitDec16(const pValue: TBcd; const pColumn: string): TBcd;
const
  DIGITS_16 = 16;
begin
  Result:= FitDigits(pValue, pColumn, DIGITS_16);
end;

function FitDec34(const pValue: TBcd; const pColumn: string): TBcd;
const
  DIGITS_34 = 34;
begin
  Result:= FitDigits(pValue, pColumn, DIGITS_34);
end;

{ the digits of a number without a point, the point stands behind digit pPoint }
function PlainNumber(const pDigits: string; pPoint: Integer): string;
begin
  if pPoint <= 0 then
    Exit('0.' + StringOfChar('0', -pPoint) + pDigits);
  if pPoint >= pDigits.Length then
    Exit(pDigits + StringOfChar('0', pPoint - pDigits.Length));
  Result:= pDigits.Substring(0, pPoint) + '.' + pDigits.Substring(pPoint);
end;

procedure CheckAnsi(const pValue, pColumn: string);
begin
  if TEncoding.ANSI.GetString(TEncoding.ANSI.GetBytes(pValue)) <> pValue then
    raise ERangeError.CreateFmt('%s: the text has a character outside the ANSI code page, which an OCTETS column cannot store', [pColumn]);
end;

function DecFloatToBcd(pField: TField): TBcd;
var
  Text: string;
  Digits: string;
  Point: Integer;
  Exponent: Integer;
begin
  if pField.IsNull then
    Exit(NullBcd);
  Text:= pField.AsString.Trim.ToUpper;
  Digits:= Text.TrimLeft(['-', '+']);
  Exponent:= 0;
  Point:= Digits.IndexOf('E');
  if Point > 0 then
  begin
    Exponent:= Digits.Substring(Point + 1).ToInteger;
    Digits:= Digits.Substring(0, Point);
  end;
  Point:= Digits.IndexOf('.');
  if Point < 0 then
    Point:= Digits.Length;
  Inc(Point, Exponent);
  Digits:= Digits.Replace('.', '');
  Dec(Point, Digits.Length - Digits.TrimLeft(['0']).Length);
  Digits:= Digits.Trim(['0']);
  if Digits = '' then
    Exit(NullBcd);
  Digits:= (if Text.StartsWith('-') then '-' else '') + PlainNumber(Digits, Point);
  if (Digits.Length > MAX_DIGITS + '-0.'.Length) or not TryStrToBcd(Digits, Result, TFormatSettings.Invariant) then
    raise ERangeError.CreateFmt('%s: %s does not fit into a TBcd', [pField.FieldName, Text]);
end;

end.
