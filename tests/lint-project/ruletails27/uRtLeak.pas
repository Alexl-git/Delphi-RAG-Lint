unit uRtLeak;

{ Fixture of object-leak (2.7: the ancestor of a class of the unit). HIT lines only. }

interface

uses
  System.Classes;

type
  TRoot = class
  end;
  TExplicit = class(TObject)
  end;
  TKid = class(TRoot)
  end;
  TBack = class(TThread)
  protected
    procedure Execute; override;
  end;
  TBackKid = class(TBack)
  end;
  IThing = interface
  end;
  TCounted = class(TInterfacedObject, IThing)
  end;

procedure LoseThem;

implementation

procedure TBack.Execute;
begin
  Sleep(1);
end;

procedure LoseThem;
begin
  TRoot.Create; // HIT
  TExplicit.Create; // HIT
  TKid.Create; // HIT
  TBackKid.Create(False);
  TCounted.Create;
  with TKid.Create do
  try
    ClassName;
  finally
    Free;
  end;
end;

end.
