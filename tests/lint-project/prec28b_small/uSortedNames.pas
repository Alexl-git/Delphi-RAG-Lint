unit uSortedNames;

{ stringlist-unsorted: Sorted set from an option, and dupAccept, which is what an unsorted list does anyway (PREC28-B). }

interface

uses
  System.Classes;

type
  TNames = class
  private
    FNames, FPlain, FLoose: TStringList;
  public
    constructor Create(ASorted: Boolean);
  end;

implementation

constructor TNames.Create(ASorted: Boolean);
begin
  inherited Create;
  FNames := TStringList.Create;
  FNames.Sorted := ASorted;
  FNames.Duplicates := dupIgnore;
  FPlain := TStringList.Create;
  FPlain.Duplicates := dupAccept;
  FLoose := TStringList.Create;
  FLoose.Sorted := False;
  FLoose.Duplicates := dupIgnore; // HIT
end;

end.