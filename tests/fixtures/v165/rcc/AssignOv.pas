unit AssignOv;

// Fixture for assign-override-unsafe-cast. Every line that must report ends in a FIRE marker comment.

interface

uses
  System.Classes;

type
  TFoo = class(TPersistent)
  public
    A: Integer;
  end;

  TBadCast = class(TPersistent)
  public
    FA: Integer;
    procedure Assign(Source: TPersistent); override;
  end;

  TBadNoFallback = class(TPersistent)
  public
    FA: Integer;
    procedure Assign(Source: TPersistent); override;
  end;

  TBadNested = class(TPersistent)
  public
    type TFooRef = class of TFoo;
    var FA: Integer;
    procedure Assign(Source: TPersistent); override;
  end;

  TGoodElse = class(TPersistent)
  public
    FA: Integer;
    procedure Assign(Source: TPersistent); override;
  end;

  TGoodAs = class(TPersistent)
  public
    FA: Integer;
    procedure Assign(Source: TPersistent); override;
  end;

  TGoodExit = class(TPersistent)
  public
    FA: Integer;
    procedure Assign(Source: TPersistent); override;
  end;

  TNearAssignTo = class(TPersistent)
  public
    FA: Integer;
    procedure AssignTo(Dest: TPersistent); override;
  end;

  TNearNoOverride = class(TPersistent)
  public
    FA: Integer;
    procedure Assign(Src: TPersistent);
  end;

implementation

procedure TBadCast.Assign(Source: TPersistent);
begin
  FA := TFoo(Source).A; // FIRE assign-override-unsafe-cast
end;

procedure TBadNoFallback.Assign(Source: TPersistent); // FIRE assign-override-unsafe-cast
begin
  if Source is TFoo then FA := TFoo(Source).A;
end;

procedure TBadNested.Assign(Source: TPersistent);
begin
  FA := TFoo(Source).A; // FIRE assign-override-unsafe-cast
end;

procedure TGoodElse.Assign(Source: TPersistent);
begin
  if Source is TFoo then FA := TFoo(Source).A
  else inherited Assign(Source);
end;

procedure TGoodAs.Assign(Source: TPersistent);
begin
  FA := (Source as TFoo).A;
end;

procedure TGoodExit.Assign(Source: TPersistent);
begin
  if not (Source is TFoo) then raise EConvertError.Create('x');
  FA := TFoo(Source).A;
end;

procedure TNearAssignTo.AssignTo(Dest: TPersistent);
begin
  TFoo(Dest).A := FA;
end;

procedure TNearNoOverride.Assign(Src: TPersistent);
begin
  FA := TFoo(Src).A;
end;

end.