unit UbaProj;

{ READ169 UBA part 2: project classes. Attaching the library must never remove these findings. }

interface

procedure ProjBag;
procedure ProjHomonym;
procedure ProjHelped;

implementation

uses
  System.Classes;

type
  TBag = class
  public
    procedure Add(const X: Integer);
  end;

  { Homonym of System.Classes.TStringList: the unit's own declaration wins. }
  TStringList = class
  public
    procedure Add(const X: Integer);
  end;

  TBag2 = class
  public
    procedure Add(const X: Integer);
  end;

  { A helper of TBag2 with an Add: it hides TBag2.Add, so the mode is not proven. }
  TBag2Helper = class helper for TBag2
  public
    procedure Add(var X: Integer);
  end;

procedure TBag.Add(const X: Integer);
begin
end;

procedure TStringList.Add(const X: Integer);
begin
end;

procedure TBag2.Add(const X: Integer);
begin
end;

procedure TBag2Helper.Add(var X: Integer);
begin
  X := 1;
end;

procedure ProjBag;
var
  B: TBag;
  P2: Integer;
begin
  B := TBag.Create;
  B.Add(P2);
  B.Free;
end;

procedure ProjHomonym;
var
  S: TStringList;
  P3: Integer;
begin
  S := TStringList.Create;
  S.Add(P3);
  S.Free;
end;

procedure ProjHelped;
var
  B2: TBag2;
  P4: Integer;
begin
  B2 := TBag2.Create;
  B2.Add(P4);
  B2.Free;
end;

end.