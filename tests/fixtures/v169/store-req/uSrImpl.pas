unit uSrImpl;

{ STORE-REQ fixture (1.69): the binding side.
  R1: FOp:= TSrOpenA.Create (ISrOpener has two implementations) ... FOp.Launch.
  R2: RegisterClass(TSrRegA) / RegisterClasses([TSrRegB, TSrRegC]) in initialization,
      FindClass('TSrRegA') and GetClass('TSrRegB') with string literals.
  R3: FCls:= TSrRegC written once, read as an argument.
  R4: uSrHost.SrEditHook:= SrShowEditor (unit-qualified) and SrViewHook:= SrShowViewer (bare). }

interface

uses
  System.Classes, uSrHost;

type
  ISrOpener = interface
    procedure Launch;
  end;

  TSrOpenA = class(TInterfacedObject, ISrOpener)
    procedure Launch;
  end;

  TSrOpenB = class(TInterfacedObject, ISrOpener)
    procedure Launch;
  end;

  TSrRegA = class(TPersistent);
  TSrRegB = class(TPersistent);
  TSrRegC = class(TPersistent);
  TSrRegClass = class of TPersistent;

  TSrMain = class
  private
    FOp: ISrOpener;
    FCls: TSrRegClass;
    procedure Take(AClass: TSrRegClass);
  public
    procedure Setup;
    procedure Run;
  end;

implementation

procedure TSrOpenA.Launch;
begin
end;

procedure TSrOpenB.Launch;
begin
end;

procedure TSrMain.Take(AClass: TSrRegClass);
begin
end;

procedure TSrMain.Setup;
begin
  FOp:= TSrOpenA.Create;
  FCls:= TSrRegC;
end;

procedure TSrMain.Run;
var
  LCls: TPersistentClass;
begin
  FOp.Launch;
  Take(FCls);
  LCls:= FindClass('TSrRegA');
  LCls:= GetClass('TSrRegB');
end;

function SrShowEditor(APlan: TObject): Boolean;
begin
  Result:= TSrRegA.Create <> nil;
end;

function SrShowViewer(APlan: TObject): Boolean;
begin
  Result:= TSrRegB.Create <> nil;
end;

initialization
  uSrHost.SrEditHook:= SrShowEditor;
  SrViewHook:= SrShowViewer;
  RegisterClass(TSrRegA);
  RegisterClasses([TSrRegB, TSrRegC]);

end.
