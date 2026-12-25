unit uClaimFmxBare;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  FMX.Forms;

type
  TClaimFmxBare = class(TForm) //~T:form-fmx
  private
    FCount: Integer;
  public
    procedure Count;
  end;

var
  ClaimFmxBare: TClaimFmxBare;

implementation

procedure TClaimFmxBare.Count;
begin
  Inc(FCount);
end;

end.
