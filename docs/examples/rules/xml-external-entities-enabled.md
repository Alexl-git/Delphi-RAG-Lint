---
rule: xml-external-entities-enabled
units: Xml.XMLIntf, Winapi.msxml
---

# xml-external-entities-enabled

A document from outside can name files and addresses as entities. The parser then reads them and puts them into the result.

## Wrong

```pascal
procedure Prepare(const ADocument: IXMLDOMDocument2);
begin
  ADocument.resolveExternals := True;
end;
```

## Right

```pascal
procedure Prepare(const ADocument: IXMLDOMDocument2);
begin
  ADocument.resolveExternals := False;
end;
```
