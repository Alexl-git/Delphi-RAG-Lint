unit uClaimFmxOk;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  FMX.Forms;

type
  TClaimFmxOk = class(TForm) //~N:form-fmx
  private
    FCount: Integer;
  public
    procedure Count;
  end;

var
  ClaimFmxOk: TClaimFmxOk;

implementation

{$R *.fmx}

procedure TClaimFmxOk.Count;
begin
  Inc(FCount);
end;

end.
