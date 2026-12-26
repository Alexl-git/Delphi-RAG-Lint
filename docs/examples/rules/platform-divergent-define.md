---
rule: platform-divergent-define
scope: project
---

# platform-divergent-define

A symbol defined for one platform only makes the two builds compile different code. The difference shows on the platform nobody tests.

## Wrong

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
    <Base>True</Base>
  </PropertyGroup>
  <PropertyGroup Condition="('$(Platform)'=='Win32' and '$(Base)'=='true') or '$(Base_Win32)'!=''">
    <Base_Win32>true</Base_Win32>
    <Base>true</Base>
  </PropertyGroup>
  <PropertyGroup Condition="('$(Platform)'=='Win64' and '$(Base)'=='true') or '$(Base_Win64)'!=''">
    <Base_Win64>true</Base_Win64>
    <Base>true</Base>
  </PropertyGroup>
  <PropertyGroup Condition="'$(Base_Win32)'!=''">
    <DCC_Define>AUDIT;$(DCC_Define)</DCC_Define>
  </PropertyGroup>
  <ProjectExtensions><BorlandProject><Platforms><Platform value="Win32">True</Platform><Platform value="Win64">True</Platform></Platforms></BorlandProject></ProjectExtensions>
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
    <DCC_Define>AUDIT;$(DCC_Define)</DCC_Define>
  </PropertyGroup>
  <ProjectExtensions><BorlandProject><Platforms><Platform value="Win32">True</Platform><Platform value="Win64">True</Platform></Platforms></BorlandProject></ProjectExtensions>
  <ItemGroup>
    <DelphiCompile Include="Example.dpr"><MainSource>MainSource</MainSource></DelphiCompile>
    <DCCReference Include="Startup.pas"/>
  </ItemGroup>
</Project>
```
