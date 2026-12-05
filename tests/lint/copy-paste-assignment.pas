unit copy_paste_assignment;

interface

implementation

uses
  System.Types;

procedure ThreeRowsOneCopied(var R: TRect; const A: TRect);
begin
  R.Left := A.Left;
  R.Top := A.Left;
  R.Right := A.Right;
end;

procedure FourRowsOneCopied(var R: TRect; const A: TRect);
begin
  R.Left := A.Left;
  R.Top := A.Top;
  R.Right := A.Top;
  R.Bottom := A.Bottom;
end;

procedure AxisPairOnly(var R: TRect; const A: TRect);
begin
  R.Left := A.Left;
  R.Top := A.Left;
end;

procedure SingleOddRow(var R: TRect; const A: TRect);
begin
  R.Top := A.Left;
end;

procedure AllDistinct(var R: TRect; const A: TRect);
begin
  R.Left := A.Left;
  R.Top := A.Top;
  R.Right := A.Right;
end;

procedure DifferentSources(var R: TRect; const A, B: TRect);
begin
  R.Left := A.Left;
  R.Top := B.Left;
  R.Right := A.Right;
end;

procedure NonAxisTwoRows(var R: TRect; const A: TRect);
begin
  R.Left := A.Left;
  R.Right := A.Left;
end;

type
  TSpan = record
    StartLine, StartCol, EndLine: Integer;
  end;

procedure OneLineSpan(var F: TSpan; const M: TSpan);
begin
  F.StartLine := M.StartLine;
  F.StartCol := M.StartCol;
  F.EndLine := M.StartLine;
end;

{ FP-F4 (1.67): the paired member must exist -- TFormRow has no EndCol, so EndCol := Data.Col is the only choice (silent);
  TFoundRow has one, so the same row is a likely slip (reported). }
type
  TFormRow = record
    Line, Col: Integer;
    Facts: string;
  end;
  TFoundRow = record
    Line, Col, EndCol: Integer;
    Facts: string;
  end;

procedure PairedMemberMissing(var Found: TFoundRow; const Data: TFormRow);
begin
  Found.Facts := Data.Facts;
  Found.Line := Data.Line;
  Found.Col := Data.Col;
  Found.EndCol := Data.Col;
end;

procedure PairedMemberMissingLocal(var Found: TFoundRow);
var
  Data: TFormRow;
begin
  Data := Default(TFormRow);
  Found.Facts := Data.Facts;
  Found.Line := Data.Line;
  Found.Col := Data.Col;
  Found.EndCol := Data.Col;
end;

procedure PairedMemberPresent(var Found: TFoundRow; const Data: TFoundRow);
begin
  Found.Facts := Data.Facts;
  Found.Line := Data.Line;
  Found.Col := Data.Col;
  Found.EndCol := Data.Col;
end;
end.
