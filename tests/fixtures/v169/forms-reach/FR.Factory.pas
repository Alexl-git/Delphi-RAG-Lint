unit FR.Factory;

{ FORMS-REACH-1 fixture: a factory that creates the form it returns. }

interface

uses
  System.Classes, FR.Report;

function NewReport(AOwner: TComponent): TfrmReport;

implementation

function NewReport(AOwner: TComponent): TfrmReport;
begin
  Result:= TfrmReport.Create(AOwner);
end;

end.