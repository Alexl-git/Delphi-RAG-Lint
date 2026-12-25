---
rule: cors-allow-any-origin
units: Web.HTTPApp
---

# cors-allow-any-origin

The star lets every web site in the world read this answer in the browser of your user. Name the site that may.

## Wrong

```pascal
procedure AllowShop(AResponse: TWebResponse);
begin
  AResponse.SetCustomHeader('Access-Control-Allow-Origin', '*');
end;
```

## Right

```pascal
procedure AllowShop(AResponse: TWebResponse);
begin
  AResponse.SetCustomHeader('Access-Control-Allow-Origin', 'https://shop.example.com');
end;
```
