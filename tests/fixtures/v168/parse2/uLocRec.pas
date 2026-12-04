unit uLocRec;

interface

type
  TWorker = class
  public
    procedure Run;
  end;

procedure UseIt;

implementation

procedure TWorker.Run;
var
  vM: record
    MA: Integer;
  end;
begin
  vM.MA := 1;
end;

procedure UseIt;
type
  TNamedLoc = record
    NA: Integer;
  end;
var
  vLoc: packed record
    LA: Integer;
  end;
  vP, vQ: record
    PA: Integer;
  end;
  vN: TNamedLoc;
  vInt: Integer;

  procedure Inner;
  var
    vIn: record
      IA: Integer;
    end;
  begin
    vIn.IA := 3;
    vLoc.LA := 4;
  end;

begin
  vLoc.LA := 2;
  vP.PA := 5;
  vN.NA := 6;
  vInt := vLoc.Nope;
  var vI: record
    XA: Integer;
  end;
  vI.XA := 7;
  Inner;
end;

procedure UseLambda;
type
  TLamProc = reference to procedure;
var
  F: TLamProc;
begin
  F := procedure
    var
      vLa: record
        LB: Integer;
      end;
    begin
      vLa.LB := 8;
      var vLi: record
        LC: Integer;
      end;
      vLi.LC := 9;
    end;
  F;
end;

end.