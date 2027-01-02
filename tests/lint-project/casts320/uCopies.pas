unit uCopies;

{ 2.20, unsafe-typecast-without-is: an object made from the class of another one has the class of that one. }

interface

uses
  uBase;

function CopyThroughVariable(pField: TField): TField;
function CopyAtOnce(pField: TField): TField;
function CopyOfAnother(pField, pOther: TField): TField;
function CopyBeforeChange(pField: TField): TField;
function CopyUntested(pSource: TField): TField;

implementation

function CopyThroughVariable(pField: TField): TField;
var
  Kind: TFieldClass;
begin
  Kind:= TFieldClass(pField.ClassType);
  Result:= Kind.Create(1);
  if pField is TMoneyField then TMoneyField(Result).Precision:= TMoneyField(pField).Precision;
end;

function CopyAtOnce(pField: TField): TField;
begin
  Result:= TFieldClass(pField.ClassType).Create(1);
  if not (pField is TMoneyField) then Exit;
  TMoneyField(Result).Precision:= 2;
end;

function CopyOfAnother(pField, pOther: TField): TField;
begin
  Result:= TFieldClass(pOther.ClassType).Create(1);
  if pField is TMoneyField then TMoneyField(Result).Precision:= 2; // HIT unsafe-typecast-without-is
end;

function CopyBeforeChange(pField: TField): TField;
begin
  Result:= TFieldClass(pField.ClassType).Create(1);
  pField:= TMoneyField.Create(3);
  if pField is TMoneyField then TMoneyField(Result).Precision:= 2; // HIT unsafe-typecast-without-is
end;

function CopyUntested(pSource: TField): TField;
begin
  Result:= TFieldClass(pSource.ClassType).Create(1);
  TMoneyField(Result).Precision:= 2; // HIT unsafe-typecast-without-is
end;

end.
