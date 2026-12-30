unit uLate;

interface

uses
  System.Classes, OutsideParts, Outside.Parts;

type
  TTank = class
  public
    constructor Create;
    procedure Refill;
    procedure Clear;
  end;

  TPump = class
  public
    procedure Refill;
  end;

  TCaller = class
  public
    procedure AskAny(AIndex: Integer);
    procedure AskOutside(AIndex: Integer);
    procedure AskKnown(ATank: TTank);
    procedure MakeOutside;
    procedure MakeQualified;
    procedure ClearList(AList: TStringList);
    procedure AskUnit;
  end;

procedure OnlyPlain;

implementation

procedure OnlyPlain;
begin
end;

constructor TTank.Create;
begin
end;

procedure TTank.Refill;
begin
end;

procedure TTank.Clear;
begin
end;

procedure TPump.Refill;
begin
end;

procedure TCaller.AskAny(AIndex: Integer);
begin
  OutsideThings[AIndex].Refill;
end;

procedure TCaller.AskOutside(AIndex: Integer);
begin
  OutsideThings[AIndex].Unheard;
end;

procedure TCaller.AskKnown(ATank: TTank);
begin
  ATank.Refill;
end;

procedure TCaller.MakeOutside;
begin
  TOutsideThing.Create;
end;

procedure TCaller.MakeQualified;
begin
  OutsideParts.TOutsideThing.Create;
end;

procedure TCaller.ClearList(AList: TStringList);
begin
  AList.Clear;
end;

procedure TCaller.AskUnit;
begin
  Outside.Parts.Refill;
end;

end.
