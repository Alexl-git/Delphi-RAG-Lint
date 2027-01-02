unit uFinder;

{ 2.20, unsafe-typecast-without-is: a call that gets the class returns an object of this class. }

interface

uses
  uBase;

type
  TJobsForm = class(TForm)
  end;

  TPlanForm = class(TForm)
  end;

function FindForm(pClass: TFormClass): TForm;
function AnyForm: TForm;
procedure Show;

implementation

var
  GForms: array [0..3] of TForm;
  GJobs: TJobsForm;

function FindForm(pClass: TFormClass): TForm;
begin
  for var I: Integer:= 0 to High(GForms) do
    if GForms[I] is pClass then Exit(GForms[I]);
  Result:= nil;
end;

function AnyForm: TForm;
begin
  Result:= GForms[0];
end;

procedure Show;
var
  Found: TForm;
begin
  var Open: TForm:= FindForm(TJobsForm);
  if Assigned(Open) then GJobs:= TJobsForm(Open);
  GJobs:= TJobsForm(FindForm(TJobsForm));
  Found:= FindForm(TJobsForm);
  GJobs:= TJobsForm(Found);
  Found:= FindForm(TPlanForm);
  GJobs:= TJobsForm(Found); // HIT unsafe-typecast-without-is
  var Other: TForm:= AnyForm;
  GJobs:= TJobsForm(Other); // HIT unsafe-typecast-without-is
  Open:= Other;
  GJobs:= TJobsForm(Open); // HIT unsafe-typecast-without-is
end;

end.
