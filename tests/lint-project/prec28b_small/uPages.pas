unit uPages;

{ prefer-case, missing-begin-update: pages are no constants, a menu has no BeginUpdate (PREC28-B). }

interface

uses
  System.TypInfo, Vcl.Menus, Vcl.StdCtrls;

type
  TPage = class
  end;

  TPages = class
  private
    FActive: TPage;
    FFirst: TPage;
    FSecond: TPage;
    FThird: TPage;
  public
    function Title: string;
    function KindOf(AType: PTypeInfo): string;
    function NameOf(ANumber: Integer): string;
    function PlaceOf(ANumber: Integer): string;
    procedure Fill(AMenu: TPopupMenu; AList: TListBox);
  end;

implementation

function TPages.Title: string;
begin
  if FActive = FFirst then
    Result := 'first'
  else if FActive = FSecond then
    Result := 'second'
  else if FActive = FThird then
    Result := 'third'
  else
    Result := '';
end;

function TPages.KindOf(AType: PTypeInfo): string;
begin
  if AType = TypeInfo(Integer) then
    Result := 'integer'
  else if AType = TypeInfo(string) then
    Result := 'string'
  else if AType = TypeInfo(Boolean) then
    Result := 'boolean'
  else
    Result := '';
end;

function TPages.NameOf(ANumber: Integer): string;
begin
  if ANumber = 1 then // HIT
    Result := 'one'
  else if ANumber = 2 then
    Result := 'two'
  else if ANumber = 3 then
    Result := 'three'
  else
    Result := '';
end;

{ a computed value is no case label }
function TPages.PlaceOf(ANumber: Integer): string;
begin
  if ANumber = Length(NameOf(1)) then
    Result := 'one'
  else if ANumber = Length(NameOf(2)) then
    Result := 'two'
  else if ANumber = Length(NameOf(3)) then
    Result := 'three';
  if ANumber = Ord('A') then // HIT
    Result := 'a'
  else if ANumber = Ord('B') then
    Result := 'b'
  else if ANumber = Ord('C') then
    Result := 'c'
  else
    Result := '';
end;

procedure TPages.Fill(AMenu: TPopupMenu; AList: TListBox);
var
  Index: Integer;
begin
  for Index := 1 to 9 do
    AMenu.Items.Add(NewLine);
  for Index := 1 to 9 do
    AList.Items.Add(NameOf(Index));
end;

end.
