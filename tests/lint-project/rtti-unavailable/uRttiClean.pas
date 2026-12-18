unit uRttiClean;

{ Fixture of the rtti-unavailable rule: a clean component unit -- no finding at all. }

interface

uses
  System.Classes;

type
  TCleanKind = (ckNone, ckOne, ckTwo);

  TCleanComponent = class(TComponent)
  private
    FKind: TCleanKind;
    FCaption: string;
  published
    property Kind: TCleanKind read FKind write FKind;
    property Caption: string read FCaption write FCaption;
  end;

  { FP170 (1.70): a METHOD named Published is no section keyword -- this class has no published
    section, so published-without-persistent must not fire (INT-170 false finding on TEditCheckSession). }
  TCleanHandler = class
  strict private
    procedure Published(const AMethod: string);
  public
    procedure Run;
  end;

implementation

procedure TCleanHandler.Published(const AMethod: string);
begin
end;

procedure TCleanHandler.Run;
begin
  Published('');
end;

end.
