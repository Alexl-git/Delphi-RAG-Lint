unit FR2.Openers;

{ FORMS-REACH-2 fixture: polymorphic launchers.
  ISoleOpener.OpenSole  -- ONE implementation (TSoleOpener): dispatch PROVED
  IMultiOpener.OpenMulti -- TWO implementations (TMultiA opens frmMulti): dispatch UNPROVED
  TLauncherBase.Launch  -- virtual abstract, ONE override (TLauncherImpl): dispatch PROVED }

interface

type
  ISoleOpener = interface
    ['{2B0E6C1A-5D7F-4C38-9A41-6E0F2D3B1A01}']
    procedure OpenSole;
  end;

  IMultiOpener = interface
    ['{2B0E6C1A-5D7F-4C38-9A41-6E0F2D3B1A02}']
    procedure OpenMulti;
  end;

  TSoleOpener = class(TInterfacedObject, ISoleOpener)
  public
    procedure OpenSole;
  end;

  TMultiA = class(TInterfacedObject, IMultiOpener)
  public
    procedure OpenMulti;
  end;

  TMultiB = class(TInterfacedObject, IMultiOpener)
  public
    procedure OpenMulti;
  end;

  TLauncherBase = class
  public
    procedure Launch; virtual; abstract;
  end;

  TLauncherImpl = class(TLauncherBase)
  public
    procedure Launch; override;
  end;

implementation

uses
  FR2.Sole, FR2.Multi, FR2.Abs;

procedure TSoleOpener.OpenSole;
begin
  TfrmSole.Create(nil).ShowModal;
end;

procedure TMultiA.OpenMulti;
begin
  TfrmMulti.Create(nil).ShowModal;
end;

procedure TMultiB.OpenMulti;
begin
end;

procedure TLauncherImpl.Launch;
begin
  TfrmAbs.Create(nil).ShowModal;
end;

end.