unit IdMessage;

{ Stand-in for the Indy mail units: only the members the taint catalogue names. }

interface

uses
  System.Classes;

type
  TIdHeaderList = class(TStringList)
  public
    procedure AddValue(const AName, AValue: string);
  end;

  TIdEMailAddressItem = class
  private
    FAddress: string;
    FName: string;
  public
    property Address: string read FAddress write FAddress;
    property Name: string read FName write FName;
  end;

  TIdMessage = class
  private
    FSubject: string;
    FReferences: string;
    FBody: TStrings;
    FFrom: TIdEMailAddressItem;
    FExtraHeaders: TIdHeaderList;
  public
    procedure AddHeader(const AValue: string);
    property Subject: string read FSubject write FSubject;
    property References: string read FReferences write FReferences;
    property Body: TStrings read FBody;
    property From: TIdEMailAddressItem read FFrom;
    property ExtraHeaders: TIdHeaderList read FExtraHeaders;
  end;

  TCertificate = class
  private
    FSubject: string;
  public
    property Subject: string read FSubject write FSubject;
  end;

implementation

procedure TIdHeaderList.AddValue(const AName, AValue: string);
begin
end;

procedure TIdMessage.AddHeader(const AValue: string);
begin
end;

end.
