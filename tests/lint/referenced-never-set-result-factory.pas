unit rnsresult;
{ referenced-never-set (v167 TAILS167B B4): a private field written only as
  Result.<field> inside a FUNCTION RETURNING the class -- another class's method
  or a plain routine of this unit (a factory) -- is written, not "never set".
  FKind and FName must stay silent; FNever (read, never written) must fire, and so
  must TDataModuleReport.FOther: the Result.FOther writes belong to TOtherReport
  (BuildOther, and Inner, a nested function with its OWN Result). }
interface
type
  TReportKind = (rkNone, rkList, rkDetail);
  TDataModuleReport = class
  private
    FKind: TReportKind;
    FName: string;
    FNever: Integer;
    FOther: Integer;
  public
    function KindName: string;
  end;
  TOtherReport = class
  private
    FOther: Integer;
  public
    function Total: Integer;
  end;
  TDataModuleModel = class
  public
    function Build: TDataModuleReport;
    function BuildOther: TOtherReport;
  end;
function BuildNamed: TDataModuleReport;
implementation
function TDataModuleReport.KindName: string;
begin
  if FKind = rkList then Result:= FName else Result:= '';
  if FNever + FOther > 0 then Result:= '';
end;
function TOtherReport.Total: Integer;
begin
  Result:= FOther;
end;
function TDataModuleModel.Build: TDataModuleReport;
begin
  Result:= TDataModuleReport.Create;
  Result.FKind:= rkList;
end;
function TDataModuleModel.BuildOther: TOtherReport;
begin
  Result:= TOtherReport.Create;
  Result.FOther:= 1;
end;
function BuildNamed: TDataModuleReport;
  function Inner: TOtherReport;
  begin
    Result:= TOtherReport.Create;
    Result.FOther:= 2;
  end;
begin
  Result:= TDataModuleReport.Create;
  Result.FName:= 'n';
  Inner;
end;
end.