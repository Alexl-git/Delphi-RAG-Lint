unit uClaimFormBare;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  Vcl.Forms;

type
  TClaimFormBare = class(TForm) //~T:form-vcl
  private
    FCount: Integer;
  public
    procedure Count;
  end;

var
  ClaimFormBare: TClaimFormBare;

implementation

procedure TClaimFormBare.Count;
begin
  Inc(FCount);
end;

end.
