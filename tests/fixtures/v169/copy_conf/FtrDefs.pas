unit FtrDefs;

{ EXT169 COPY-CONF fixture: the M2022 FTRDEFS.PAS shape (lines 68, 276-277, 445). TFeature descends the library
  TComponent and declares Create(Owner) plus Create1(Owner, pFldrID, pID); the body of the 3-parameter one is
  written as TFeature.Create (FTRDEFS.PAS:445). Callers say TFeature.Create(Owner, F, I): no declared Create
  fits 3 arguments. Through the LIBRARY unit the call edge is certain (TFeature.Create, the only candidate);
  through the COPY of System.Classes the copy's TComponent.Create joins the candidate set and the same edge
  turns ambiguous. Markers F1..F3 name the lines the runner reads. }

interface

uses
  System.Classes;

type
  TFeature = class(TComponent)
  public
    constructor Create(Owner: TComponent); overload; override;
    constructor Create1(Owner: TComponent; const pFldrID, pID: Integer); overload;
  end;

function MakeFeature3(AOwner: TComponent): TFeature;
function MakeFeature1(AOwner: TComponent): TFeature;
procedure UseCopy(AOwner: TComponent);

implementation

constructor TFeature.Create(Owner: TComponent);
begin
  inherited Create(Owner);
end;

constructor TFeature.Create(Owner: TComponent; const pFldrID, pID: Integer);
begin
  inherited Create(Owner);
end;

function MakeFeature3(AOwner: TComponent): TFeature;
begin
  Result:= TFeature.Create(AOwner, 1, 2); // F1
end;

function MakeFeature1(AOwner: TComponent): TFeature;
begin
  Result:= TFeature.Create(AOwner); // F2
end;

procedure UseCopy(AOwner: TComponent);
begin
  AOwner.COnly; // F3
end;

end.