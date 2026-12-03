unit rbbclassarg;

interface

uses Classes;

type
  TThing = class(TObject)
  end;

procedure DriveClass(AClass: TClass);
procedure DriveInstance(Instance: TObject);
procedure DriveInstanceExpr(Instance: TObject);
procedure DriveDerived(T: TThing);
procedure DriveComponent(C: TComponent);
procedure DriveBothExact(P: TPersistent);

implementation

function FindInfo(AClass: TClass; const PropName: string): Pointer; overload;
begin
  Result := nil;
end;

function FindInfo(Instance: TObject; const PropName: string): Pointer; overload;
begin
  Result := nil;
end;

procedure Show(const O: TObject; const N: Integer); overload;
begin
end;

procedure Show(const P: TPersistent; const N: Integer); overload;
begin
end;

procedure DriveClass(AClass: TClass);
begin
  FindInfo(AClass, 'Name');
end;

procedure DriveInstance(Instance: TObject);
begin
  FindInfo(Instance, 'Name');
end;

procedure DriveInstanceExpr(Instance: TObject);
begin
  FindInfo(Instance.ClassType, 'Name');
end;

procedure DriveDerived(T: TThing);
begin
  FindInfo(T, 'Name');
end;

procedure DriveComponent(C: TComponent);
begin
  Show(C, 1);
end;

procedure DriveBothExact(P: TPersistent);
begin
  Show(P, 1);
end;

end.
