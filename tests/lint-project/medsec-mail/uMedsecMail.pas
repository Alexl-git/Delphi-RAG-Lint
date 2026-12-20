unit uMedsecMail;

{ Text from an HTTP request in a mail header. A line marked HIT must carry a taint-mail-header finding; every other
  line must not. }

interface

uses
  System.SysUtils, System.Classes, Vcl.StdCtrls, Web.HTTPApp, IdMessage;

type
  TContactMail = class
  public
    procedure Subject(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure Extra(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure FromAddress(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure RawHeader(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure BodyOnly(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure Stripped(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure Refused(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure Helper(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure Number(const ARequest: TWebRequest; const AMsg: TIdMessage);
    procedure Desktop(const AEdit: TEdit; const AMsg: TIdMessage);
    procedure CommandLine(const AMsg: TIdMessage);
    procedure Certificate(const ARequest: TWebRequest; const ACert: TCertificate);
    procedure Fixed(const AMsg: TIdMessage);
  end;

implementation

function OneLine(const AText: string): string;
begin
  Result := StringReplace(StringReplace(AText, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
end;

procedure SetSubject(const AMsg: TIdMessage; const AText: string);
begin
  AMsg.Subject := 'Contact: ' + AText; // HIT
end;

procedure TContactMail.Subject(const ARequest: TWebRequest; const AMsg: TIdMessage);
begin
  AMsg.Subject := ARequest.ContentFields.Values['subject']; // HIT
  SetSubject(AMsg, ARequest.ContentFields.Values['subject']);
end;

procedure TContactMail.Extra(const ARequest: TWebRequest; const AMsg: TIdMessage);
var
  LName: string;
begin
  LName := ARequest.ContentFields.Values['name'];
  AMsg.ExtraHeaders.Values['X-Name'] := LName; // HIT
  AMsg.ExtraHeaders.AddValue('X-Name', LName); // HIT
end;

procedure TContactMail.FromAddress(const ARequest: TWebRequest; const AMsg: TIdMessage);
begin
  AMsg.From.Address := ARequest.ContentFields.Values['email']; // HIT
end;

procedure TContactMail.RawHeader(const ARequest: TWebRequest; const AMsg: TIdMessage);
begin
  AMsg.AddHeader('X-Page: ' + ARequest.ContentFields.Values['page']); // HIT
end;

procedure TContactMail.BodyOnly(const ARequest: TWebRequest; const AMsg: TIdMessage);
begin
  AMsg.Body.Text := ARequest.ContentFields.Values['text'];
end;

procedure TContactMail.Stripped(const ARequest: TWebRequest; const AMsg: TIdMessage);
var
  LText: string;
begin
  LText := ARequest.ContentFields.Values['subject'];
  LText := StringReplace(LText, sLineBreak, ' ', [rfReplaceAll]);
  AMsg.Subject := LText;
end;

procedure TContactMail.Refused(const ARequest: TWebRequest; const AMsg: TIdMessage);
var
  LText: string;
begin
  LText := ARequest.ContentFields.Values['subject'];
  if LText.IndexOfAny([#13, #10]) >= 0 then
    Exit;
  AMsg.Subject := LText;
end;

procedure TContactMail.Helper(const ARequest: TWebRequest; const AMsg: TIdMessage);
begin
  AMsg.Subject := OneLine(ARequest.ContentFields.Values['subject']);
end;

procedure TContactMail.Number(const ARequest: TWebRequest; const AMsg: TIdMessage);
begin
  AMsg.Subject := 'Order ' + IntToStr(StrToIntDef(ARequest.ContentFields.Values['id'], 0));
end;

procedure TContactMail.Desktop(const AEdit: TEdit; const AMsg: TIdMessage);
begin
  AMsg.Subject := AEdit.Text;
end;

procedure TContactMail.CommandLine(const AMsg: TIdMessage);
begin
  AMsg.Subject := ParamStr(1);
end;

procedure TContactMail.Certificate(const ARequest: TWebRequest; const ACert: TCertificate);
begin
  ACert.Subject := ARequest.ContentFields.Values['cn'];
end;

procedure TContactMail.Fixed(const AMsg: TIdMessage);
begin
  AMsg.Subject := 'Weekly report';
end;

end.
