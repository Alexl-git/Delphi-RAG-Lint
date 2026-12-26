unit uKeyList;

interface

uses
  System.Generics.Collections;

type
  TBar = class
  private
    FButtons: TDictionary<Integer, string>;
    FIds: TList<Integer>;
    procedure Enroll(pId: Integer);
  public
    procedure Define(pId: Integer; const pText: string);
    procedure Show;
    procedure Load(pId: Integer);
    procedure Click(pId: Integer);
  end;

implementation

procedure TBar.Define(pId: Integer; const pText: string);
begin
  FButtons.Add(pId, pText);
  FIds.Add(pId);
end;

procedure TBar.Enroll(pId: Integer);
begin
  FButtons.AddOrSetValue(pId, '');
end;

procedure TBar.Show;
var
  Id: Integer;
begin
  for Id in FIds do
    Writeln(FButtons[Id]);
end;

procedure TBar.Load(pId: Integer);
begin
  Enroll(pId);
  Writeln(FButtons[pId]);
end;

procedure TBar.Click(pId: Integer);
begin
  Writeln(FButtons[pId]); // HIT
end;

end.
