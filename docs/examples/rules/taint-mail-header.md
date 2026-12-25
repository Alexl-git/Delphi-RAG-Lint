---
rule: taint-mail-header
units: Web.HTTPApp, IdMessage, System.SysUtils, System.Classes
scope: project
---

# taint-mail-header

A line break in the subject ends the header line. The caller then adds lines of his own, for example more recipients.

## Wrong

```pascal
procedure FillMail(AMail: TIdMessage; ARequest: TWebRequest);
begin
  var Title: string := ARequest.ContentFields.Values['title'];
  AMail.Subject := Title;
end;
```

## Right

```pascal
procedure FillMail(AMail: TIdMessage; ARequest: TWebRequest);
begin
  var Title: string := ARequest.ContentFields.Values['title'];
  AMail.Subject := Title.Replace(#13, ' ').Replace(#10, ' ');
end;
```
