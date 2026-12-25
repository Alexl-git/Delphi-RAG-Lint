unit uFieldRtti;

{ field-written-never-read: this unit reads fields through RTTI, so none of its fields is judged. }

interface

type
  TByRtti = class
  private
    FNever: Integer;
  public
    procedure Fill;
    function Count: Integer;
  end;

implementation

uses
  System.Rtti;

procedure TByRtti.Fill;
begin
  FNever:= 1;
end;

function TByRtti.Count: Integer;
var
  Context: TRttiContext;
begin
  Result:= Length(Context.GetType(ClassType).GetFields);
end;

end.
