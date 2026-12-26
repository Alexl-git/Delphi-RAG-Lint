---
rule: ifdef-undefined-symbol
scope: project
---

# ifdef-undefined-symbol

No build defines this symbol, so the branch is never compiled. Usually the name is mistyped.

## Wrong

```pascal Startup.pas
unit Startup;

interface

procedure Start;

implementation

procedure Start;
begin
  {$IFDEF AUDTI}
  Writeln('audit on');
  {$ENDIF}
end;

end.
```

```text Example.dproj
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Example.dpr</MainSource>
    <DCC_Define>AUDIT</DCC_Define>
  </PropertyGroup>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```

## Right

```pascal Startup.pas
unit Startup;

interface

procedure Start;

implementation

procedure Start;
begin
  {$IFDEF AUDIT}
  Writeln('audit on');
  {$ENDIF}
end;

end.
```

```text Example.dproj
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Example.dpr</MainSource>
    <DCC_Define>AUDIT</DCC_Define>
  </PropertyGroup>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```
