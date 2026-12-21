unit uX23iTypes;

interface

type
  TX23iRec = record
    Ac: Integer;
    procedure Bump;
  end;
  PX23iRec = ^TX23iRec;

  TX23iTbl = array[1..26] of TX23iRec;
  PX23iTbl = ^TX23iTbl;

  TX23iOther = record
    Zz: Integer;
  end;
  PX23iOther = ^TX23iOther;

  TX23iIntHelper = record helper for Integer
    function Twice: Integer;
  end;

var
  X23iAnon: ^TX23iTbl;
  X23iPTbl: PX23iTbl;
  X23iRaw: Pointer;
  X23iPRec: PX23iRec;

function X23iGetP: PX23iRec;

implementation

function X23iGetP: PX23iRec;
begin
  Result:= X23iPRec;
end;

procedure TX23iRec.Bump;
begin
end;

function TX23iIntHelper.Twice: Integer;
begin
  Result:= Self * 2;
end;

end.